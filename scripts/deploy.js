
// scripts/deploy-local.js
const hre = require("hardhat");

async function main() {
  console.log("=== ЛОКАЛЬНОЕ РАЗВЕРТЫВАНИЕ DEX ===");
  
  // Получаем аккаунты
  const [deployer, user1, user2, user3] = await hre.ethers.getSigners();
  
  console.log("\n👥 Доступные аккаунты:");
  console.log("1. Deployer:", deployer.address);
  console.log("2. User 1:", user1.address);
  console.log("3. User 2:", user2.address);
  console.log("4. User 3:", user3.address);
  
  // Балансы
  console.log("\n💰 Балансы:");
  for (const [index, signer] of [deployer, user1, user2, user3].entries()) {
    const balance = await hre.ethers.provider.getBalance(signer.address);
    console.log(`${index + 1}. ${signer.address.slice(0, 10)}...: ${hre.ethers.formatEther(balance)} ETH`);
  }
  
  // Развертываем DEX контракт
  console.log("\nРазвертываем DecentralizedExchange...");
  const DEX = await hre.ethers.getContractFactory("DecentralizedExchange");
  //password=12345678
  const dex = await DEX.deploy("0x8d969eef6ecad3c2");
  await dex.waitForDeployment();
  const dexAddress = await dex.getAddress();
  console.log("DEX развернут по адресу:", dexAddress);
  
  // Создаем тестовые токены
  console.log("\nСоздаем тестовые токены...");
  const MockToken = await hre.ethers.getContractFactory("MockERC20");
  
  const tokens = [
    { name: "Test USDC", symbol: "USDC" },
    { name: "Test DAI", symbol: "DAI" },
    { name: "Test WBTC", symbol: "WBTC" }
  ];
  
  for (const token of tokens) {
    const mockToken = await MockToken.deploy(
      token.name,
      token.symbol,
      hre.ethers.parseUnits("1000000", 18)
    );
    await mockToken.waitForDeployment();
    
    const tokenAddress = await mockToken.getAddress();
    console.log(`${token.symbol}: ${tokenAddress}`);
    
    // Добавляем токен в DEX как поддерживаемый
    await dex.addSupportedToken(tokenAddress);
    console.log(`   Добавлен в DEX как поддерживаемый`);
    
    // Распределяем токены между пользователями
    await mockToken.transfer(user1.address, hre.ethers.parseUnits("1000", 18));
    await mockToken.transfer(user2.address, hre.ethers.parseUnits("1000", 18));
  }
  
  console.log("\nЛОКАЛЬНАЯ СЕТЬ ГОТОВА!");
  console.log("\nАдреса для подключения:");
  console.log("DEX контракт:", dexAddress);
  console.log("RPC URL: http://localhost:8545");
  console.log("Chain ID: 1337");
  
  return { dexAddress, deployer: deployer.address };
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Ошибка:", error);
    process.exit(1);
  });