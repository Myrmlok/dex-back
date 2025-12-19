// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
//децентрализованная система обмена токенами
contract DecentralizedExchange is Ownable{

    // Структуры для хранения данных
    struct ExchangeRecord {
        address user;
        address tokenIn;
        address tokenOut;
        uint256 amountIn;
        uint256 amountOut;
        uint256 timestamp;
        uint256 exchangeRate;
    }
    struct BalancePair{
        uint256 balance;
        bool exist;
    }
    //структура баланса пользователей
    struct UserBalance {
        mapping(address => BalancePair) balances; // adress token - amount
        address[] tokens; // user`s tokens
    }
    mapping ( address => bytes8 ) private registerUsers;
    mapping ( address => UserBalance ) private userBalances;

    ExchangeRecord[] public exchangeHistory;
    mapping(address=>bool) public supportedTokens;//
    


    constructor(bytes8 password)payable  Ownable(msg.sender) {
        registerUsers[msg.sender] = password;
    }

    uint256 public constant FEE_DENOMINATOR = 10000;
    uint256 public constant FEE_PERCENT = 100; // 1% fee
    address public feeRecipient;

    // События 0
    event TokensDeposited(address indexed user, address indexed token, uint256 amount);
    event TokensWithdrawn(address indexed user, address indexed token, uint256 amount);
    event TokensExchanged(
        address indexed user,
        address indexed tokenIn,
        address indexed tokenOut,
        uint256 amountIn,
        uint256 amountOut,
        uint256 exchangeRate
    );
    event TokenSupported(address indexed token);
    event TokenUnsupported(address indexed token);
    event FeeRecipientChanged(address indexed newFeeRecipient);
    // Функция для установки получателя комиссии
    function setFeeRecipient(address _feeRecipient) external onlyOwner {
        feeRecipient = _feeRecipient;
        emit FeeRecipientChanged(_feeRecipient);
    }
    //модификация только для поддерживаемых токенов
    modifier onlySupportedToken(address token) {
        require(supportedTokens[token], "Token not supported");
        _;
    }
    //модификация сумма больше 0
    modifier amountGreaterZero(uint256 amount ){
        require(amount>0,"Amount must be greater than 0");
        _;
    }
    //добавить поддерживаемый токен
    function addSupportedToken(address token) external onlyOwner {
        require(token != address(0), "Invalid token address");
        supportedTokens[token] = true;
        emit TokenSupported(token);
    }
    //удалить поддерживаемый токен
    function removeSupportedToken(address token) external onlyOwner {  
        require(token != address(0), "Invalid token address");
        supportedTokens[token] = false;
        emit TokenUnsupported(token);
    }
    //функция регистрации
    function register(bytes8 password) external {
        require(registerUsers[msg.sender]==0x0,"User already registered");
        registerUsers[msg.sender]=password;
    }
    //проверка авторизации
    modifier authUser(address user, bytes8 password){
        require (registerUsers[user] == password,"user not auth");
        _;
    }
    //положить на платформу токены
    function depositToken(address token,uint256 amount,bytes8 password) external onlySupportedToken(token) authUser(msg.sender,password)   {
        require(amount>0,"Amount must be greater than 0");
        // Переводим токены от пользователя к контракту
        bool successApprove = IERC20(token).approve(address(this), amount);
        require(successApprove,"user not approved");
        bool success = IERC20(token).transferFrom(msg.sender, address(this), amount);
        require(success, "Token transfer failed");

        _updateUserBalance(msg.sender,token,amount,true);
        emit TokensDeposited(msg.sender, token, amount);
    }
    //забрать из платформы токены
    function withdrawToken(address token,uint256 amount,bytes8 password) external onlySupportedToken(token) authUser(msg.sender,password) {
        require(amount>0,"Amount must be greater than 0");
        require(getUserBalance(msg.sender, token) >= amount, "Insufficient balance");
        bool success = IERC20(token).transfer(msg.sender, amount);
        require(success, "Token transfer failed");
        _updateUserBalance(msg.sender,token,amount,false);
  
        emit TokensWithdrawn(msg.sender, token, amount);
    }
    //обновить баланс пользователя
    function _updateUserBalance(address user, address token, uint256 amount,bool isDeposit) internal {
        UserBalance storage userBalance = userBalances[user];
        if (isDeposit) {
            if(!userBalance.balances[token].exist){
                userBalance.tokens.push(token);
            }
            userBalance.balances[token].exist=true;
            userBalance.balances[token].balance+=amount;
        } 
        else {
            userBalance.balances[token].balance-=amount;
        }
    }
    
    //обмен курсов
    // Обмен токенов
    function exchangeTokens(
        address tokenIn,
        address tokenOut,
        uint256 amountIn,
        bytes8 password
    ) external onlySupportedToken(tokenIn) onlySupportedToken(tokenOut) amountGreaterZero(amountIn) authUser(msg.sender,password) {
        require(getUserBalance(msg.sender, tokenIn) >= amountIn, "Insufficient balance");
        require(tokenIn != tokenOut, "Cannot exchange same tokens");
        
        // Рассчитываем курс обмена (здесь упрощенная логика)
        uint256 exchangeRate = calculateExchangeRate(tokenIn, tokenOut, amountIn);
        require(exchangeRate > 0, "Invalid exchange rate");
        
        // Рассчитываем сумму с учетом комиссии
        uint256 fee = (amountIn * FEE_PERCENT) / FEE_DENOMINATOR;
        uint256 amountAfterFee = amountIn - fee;
        
        // Рассчитываем выходную сумму
        uint256 amountOut = (amountAfterFee * exchangeRate) / 1e18;
        require(amountOut > 0, "Amount out too small");
        
        // Проверяем ликвидность в контракте
        require(
            IERC20(tokenOut).balanceOf(address(this)) >= amountOut,
            "Insufficient liquidity"
        );
        
        // Обновляем балансы пользователя
        _updateUserBalance(msg.sender, tokenIn, amountIn, false);
        _updateUserBalance(msg.sender, tokenOut, amountOut, true);
        
        // Комиссия остается в контракте
        if (fee > 0) {
            _updateUserBalance(owner(), tokenIn, fee, true);
        }
        
        // Записываем историю обмена
        ExchangeRecord memory record = ExchangeRecord({
            user: msg.sender,
            tokenIn: tokenIn,
            tokenOut: tokenOut,
            amountIn: amountIn,
            amountOut: amountOut,
            timestamp: block.timestamp,
            exchangeRate: exchangeRate
        });
        
        exchangeHistory.push(record);
        
        emit TokensExchanged(msg.sender, tokenIn, tokenOut, amountIn, amountOut, exchangeRate);
    }
    

    // Расчет курса обмена (упрощенная реализация)
    function calculateExchangeRate (
        address tokenIn,
        address tokenOut,
        uint256 amountIn
    ) public view returns (uint256) {
        // В реальной реализации здесь была бы сложная логика расчета курса
        // Для примера используем упрощенный подход на основе балансов контракта
        
        uint256 balanceIn = IERC20(tokenIn).balanceOf(address(this));
        uint256 balanceOut = IERC20(tokenOut).balanceOf(address(this));
        
        require(balanceIn > 0 && balanceOut > 0, "Insufficient liquidity");
        
        // Упрощенная формула постоянного продукта (как в s)
        uint256 amountInWithFee = amountIn * (FEE_DENOMINATOR - FEE_PERCENT);
        uint256 numerator = amountInWithFee * balanceOut;
        uint256 denominator = (balanceIn * FEE_DENOMINATOR) + amountInWithFee;
        
        return (numerator * 1e18) / denominator;
    }

     //получить список токенов пользователя
    function getUserTokens(address user) public view returns (address[] memory) {
        return userBalances[user].tokens;
    }
    function getCurrentTokens()public view returns ( address[] memory){
        return userBalances[msg.sender].tokens;
    }
    //получить баланс пользователя
    function getUserBalance(address user, address token) public view returns (uint256) {
        return userBalances[user].balances[token].balance;
    }
}