const hre = require("hardhat");
async function main() {
  const SponsorFactory = await hre.ethers.getContractFactory("NexusSponsorPool");
  const pool = await SponsorFactory.deploy();
  await pool.deployed();
  console.log("-> Nexus Sponsor Pool active at:", pool.address);
}
main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
