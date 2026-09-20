const { exec } = require("child_process");
const fs = require("fs");
const path = require("path");
const os = require("os");

function findCoffeeScript() {
  const candidates = [
    path.join(os.homedir(), ".local", "bin", "coffee"),
    path.join(os.homedir(), ".tinycast", "scripts", "coffee"),
    "/usr/local/bin/coffee",
    path.join(__dirname, "..", "coffee"),
    path.join(__dirname, "coffee"),
  ];

  for (const p of candidates) {
    try {
      if (fs.existsSync(p)) {
        return p;
      }
    } catch (_) {}
  }
  return "coffee";
}

module.exports = async function Command() {
  const scriptPath = findCoffeeScript();

  return new Promise((resolve) => {
    exec(`"${scriptPath}" toggle`, () => {
      resolve();
    });
  });
};
