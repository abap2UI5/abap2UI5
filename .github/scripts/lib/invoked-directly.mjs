// "Was this module started as the script, or imported?" - for a file that is
// both. Pass it import.meta.url.
//
// Both sides are resolved: node hands a script started through a symbolic
// link its REAL path in import.meta.url and the link in argv[1], and a plain
// comparison answered no - the script did nothing and exited 0. And an
// importer whose own argv[1] is no file path (`node build`) is not this
// script, rather than an exception.
import { realpathSync } from "node:fs";
import { fileURLToPath } from "node:url";

/**
 * @param {string} moduleUrl  import.meta.url of the asking module
 * @returns {boolean}         whether node was started with that very file
 */
export function invokedDirectly(moduleUrl) {
  try {
    return process.argv[1] !== undefined
      && realpathSync(process.argv[1]) === realpathSync(fileURLToPath(moduleUrl));
  } catch {
    return false;
  }
}
