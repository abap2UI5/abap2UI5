#!/usr/bin/env node
/*
 * plugin-eval-launch — starts the plugin's MCP server for ONE eval run on a
 * port of its own.
 *
 * The server's local backend listens on A2UI5_MCP_PORT, 3000 when unset,
 * and refuses to start when the port is taken. Eval runs go two at a time,
 * and an interactive session on the same machine may hold 3000 already - so
 * every run's app would fail to start for a reason that is the machine's,
 * not the plugin's, and the plugin arm would be scored on it. plugin-eval.mjs
 * therefore registers the server in its copy of the plugin as
 *
 *   node plugin-eval-launch.mjs <the server's command> <its arguments...>
 *
 * and this picks a free port, sets A2UI5_MCP_PORT (unless it is set
 * already) and runs the command with stdio passed through - the MCP
 * conversation is the child's own. Its exit code is this one's.
 */
import { spawn } from 'node:child_process';
import net from 'node:net';

function freePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.once('error', reject);
    srv.listen(0, '127.0.0.1', () => {
      const { port } = srv.address();
      srv.close(() => resolve(port));
    });
  });
}

const [command, ...args] = process.argv.slice(2);
if (!command) {
  process.stderr.write('plugin-eval-launch: no command\n');
  process.exit(2);
}
const port = process.env.A2UI5_MCP_PORT || String(await freePort());
const child = spawn(command, args, { stdio: 'inherit', env: { ...process.env, A2UI5_MCP_PORT: port } });
for (const sig of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(sig, () => child.kill(sig));
child.on('error', (e) => {
  process.stderr.write(`plugin-eval-launch: ${e.message}\n`);
  process.exit(127);
});
child.on('exit', (code, signal) => process.exit(code ?? (signal ? 1 : 0)));
