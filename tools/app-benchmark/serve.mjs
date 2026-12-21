// One transpiled runtime per process. Let the browser driver time out and
// terminate even if an app blocks the server's event loop.
import { pathToFileURL } from "node:url";
const { serve } = await import(pathToFileURL(process.argv[2]));
const server = await serve({ port: 0 });
process.send(server.address().port);
