const vscode = require('vscode');
const { spawn, execFile } = require('child_process');
const fs = require('fs');
const path = require('path');

let helperChild = null;
let extensionPathRef = '';

function getHelperPath() {
  const cfg = vscode.workspace.getConfiguration('antigravityAutoFocus');
  const configured = (cfg.get('helperExePath') || '').trim();
  if (configured && fs.existsSync(configured)) {
    return path.resolve(configured);
  }

  if (extensionPathRef) {
    const bundled = path.join(
      extensionPathRef,
      'bin',
      'win32-x64',
      'flutter_application_1.exe'
    );
    if (fs.existsSync(bundled)) {
      return bundled;
    }
  }

  if (process.platform === 'win32' && process.env.LOCALAPPDATA) {
    const installed = path.join(
      process.env.LOCALAPPDATA,
      'Programs',
      'Antigravity Auto Focus & Sound',
      'flutter_application_1.exe'
    );
    if (fs.existsSync(installed)) {
      return installed;
    }
  }

  return null;
}

function findHelperProcessIds(callback) {
  if (process.platform !== 'win32') {
    callback(null, []);
    return;
  }

  const exePath = getHelperPath();
  if (!exePath) {
    callback(null, []);
    return;
  }

  const escapedPath = exePath.replace(/'/g, "''");
  const escapedName = path.basename(exePath).replace(/'/g, "''");
  const command = [
    `$exePath = '${escapedPath}';`,
    `Get-CimInstance Win32_Process -Filter "Name='${escapedName}'"`,
    `| Where-Object { $_.ExecutablePath -and [string]::Equals($_.ExecutablePath, $exePath, [System.StringComparison]::OrdinalIgnoreCase) }`,
    '| ForEach-Object { $_.ProcessId }',
  ].join(' ');

  execFile(
    'powershell.exe',
    ['-NoProfile', '-NonInteractive', '-Command', command],
    { windowsHide: true, timeout: 5000 },
    (err, stdout) => {
      if (err) {
        callback(err, []);
        return;
      }
      const pids = String(stdout)
        .split(/\s+/)
        .map((value) => Number.parseInt(value, 10))
        .filter((pid) => Number.isInteger(pid) && pid > 0);
      callback(null, pids);
    }
  );
}

function isHelperRunning(callback) {
  findHelperProcessIds((err, pids) => {
    if (err) {
      callback(false);
      return;
    }
    callback(pids.length > 0);
  });
}

function launchHelper(forceBringToFront = false) {
  const exePath = getHelperPath();
  if (!exePath) {
    if (forceBringToFront) {
      vscode.window.showWarningMessage(
        'Antigravity Auto Focus & Sound executable was not found in the extension bundle.'
      );
    }
    return;
  }

  if (process.platform !== 'win32') {
    return;
  }

  isHelperRunning((running) => {
    // Native executable also enforces a single-instance Win32 mutex and
    // brings the existing window to front when launched with forceBringToFront.
    if (running && !forceBringToFront) {
      return;
    }
    try {
      const args = forceBringToFront ? [] : ['--minimized'];
      const child = spawn(exePath, args, {
        cwd: path.dirname(exePath),
        detached: true,
        stdio: 'ignore',
        windowsHide: true,
      });
      child.once('error', (error) => {
        if (helperChild === child) helperChild = null;
        if (forceBringToFront) {
          vscode.window.showErrorMessage(
            `Failed to launch Antigravity Auto Focus & Sound: ${error.message}`
          );
        }
      });
      child.once('exit', () => {
        if (helperChild === child) helperChild = null;
      });
      if (!running) helperChild = child;
      child.unref();
    } catch (e) {
      if (forceBringToFront) {
        vscode.window.showErrorMessage(
          `Failed to launch Antigravity Auto Focus & Sound: ${e.message}`
        );
      }
    }
  });
}

function stopHelperProcess() {
  return new Promise((resolve) => {
    if (process.platform !== 'win32') {
      resolve(false);
      return;
    }
    findHelperProcessIds((lookupError, pids) => {
      if (lookupError) {
        resolve(false);
        return;
      }
      if (pids.length === 0) {
        helperChild = null;
        resolve(true);
        return;
      }

      let remaining = pids.length;
      let allStopped = true;
      for (const pid of pids) {
        execFile(
          'taskkill.exe',
          ['/PID', String(pid), '/T', '/F'],
          { windowsHide: true, timeout: 10000 },
          (error) => {
            if (error) allStopped = false;
            remaining -= 1;
            if (remaining === 0) {
              helperChild = null;
              resolve(allStopped);
            }
          }
        );
      }
    });
  });
}

function activate(context) {
  extensionPathRef = context.extensionPath;

  const statusBarItem = vscode.window.createStatusBarItem(
    vscode.StatusBarAlignment.Right,
    100
  );
  statusBarItem.text = '$(sparkle) Auto Focus & Sound: Active';
  statusBarItem.tooltip = 'Click to open Antigravity Auto Focus & Sound';
  statusBarItem.command = 'antigravityAutoFocus.openApp';
  statusBarItem.show();

  const openCmd = vscode.commands.registerCommand(
    'antigravityAutoFocus.openApp',
    () => launchHelper(true)
  );

  const focusCmd = vscode.commands.registerCommand(
    'antigravityAutoFocus.focusChat',
    async () => {
      try {
        await vscode.commands.executeCommand('antigravity.panel.focus');
      } catch (_) {
        try {
          await vscode.commands.executeCommand(
            'workbench.action.focusAuxiliaryBar'
          );
        } catch (_) {}
      }
    }
  );

  const restartCmd = vscode.commands.registerCommand(
    'antigravityAutoFocus.restartHelper',
    async () => {
      const stopped = await stopHelperProcess();
      if (!stopped) {
        vscode.window.showErrorMessage(
          'Could not safely stop the current helper process.'
        );
        return;
      }
      launchHelper(true);
    }
  );

  const stopCmd = vscode.commands.registerCommand(
    'antigravityAutoFocus.stopHelper',
    async () => {
      const stopped = await stopHelperProcess();
      if (!stopped) {
        vscode.window.showErrorMessage(
          'Could not safely stop the current helper process.'
        );
        return;
      }
      statusBarItem.text = '$(circle-slash) Auto Focus & Sound: Stopped';
      vscode.window.showInformationMessage(
        'Antigravity Auto Focus & Sound background helper stopped.'
      );
    }
  );

  const windowFocusListener = vscode.window.onDidChangeWindowState((state) => {
    if (state.focused) {
      const currentCfg = vscode.workspace.getConfiguration('antigravityAutoFocus');
      if (currentCfg.get('autoLaunchHelper', true)) {
        launchHelper(false);
      }
    }
  });

  context.subscriptions.push(
    statusBarItem,
    openCmd,
    focusCmd,
    restartCmd,
    stopCmd,
    windowFocusListener
  );

  const cfg = vscode.workspace.getConfiguration('antigravityAutoFocus');
  if (cfg.get('autoLaunchHelper', true)) {
    launchHelper(false);
  }
}

async function deactivate() {
  const cfg = vscode.workspace.getConfiguration('antigravityAutoFocus');
  if (cfg.get('stopOnDeactivate', false)) {
    await stopHelperProcess();
  }
}

module.exports = { activate, deactivate };
