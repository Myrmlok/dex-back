// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract MockERC20 is ERC20 {
    uint8 private _decimals;
    
    constructor(
        string memory name,
        string memory symbol,
        uint256 initialSupply
    ) ERC20(name, symbol) {
        _decimals = 18;
        _mint(msg.sender, initialSupply);
    }
    
    function decimals() public view virtual override returns (uint8) {
        return _decimals;
    }
    
    // Функция для тестирования - чеканка новых токенов
    function mint(address to, uint256 amount) public {
        _mint(to, amount);
    }
    
    // Функция для тестирования - сжигание токенов
    function burn(address from, uint256 amount) public {
        _burn(from, amount);
    }
}