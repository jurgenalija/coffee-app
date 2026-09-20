const { showToast, Toast } = require("@raycast/api");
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
    exec(`"${scriptPath}" status`, async (error, stdout) => {
      const output = (stdout || "").trim();

      if (output.includes("ACTIVE")) {
        await showToast({
          style: Toast.Style.Success,
          title: "☕️ Coffee is ACTIVE",
          message: "Menu bar icon is visible and Mac is awake.",
        });
      } else {
        await showToast({
          style: Toast.Style.Animated,
          title: "Coffee is Inactive",
          message: "Not active and not in the menu bar.",
        });
      }

      resolve();
    });
  });
};
