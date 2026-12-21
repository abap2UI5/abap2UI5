import fs from "node:fs";
import path from "node:path";
import { parseArgs } from "node:util";
import { exercise, launch, withBuild } from "../app-benchmark/grade.mjs";

async function check() {
  const { values, positionals } = parseArgs({ allowPositionals: true, options: {
    render: { type: "string" }, strict: { type: "boolean" },
  } });
  if (positionals.length !== 1) throw new Error("Supply a source directory or one .clas.abap file");
  const source = path.resolve(positionals[0]);
  const files = fs.lstatSync(source).isDirectory()
    ? fs.readdirSync(source).filter(f => /\.clas\.abap$/i.test(f)).sort().map(f => path.join(source, f))
    : [source];
  if (!files.length || files.some(f => !/^\w+\.clas\.abap$/i.test(path.basename(f)))) {
    throw new Error("Expected named ABAP classes in " + source);
  }
  const main = values.render?.toLowerCase();
  if (values.render !== undefined && !files.some(f => path.basename(f).toLowerCase() === main + ".clas.abap")) {
    throw new Error("The requested entry class is missing");
  }
  const result = await withBuild(files, main ? async (output, built) => {
    const browser = await launch();
    try {
      await exercise(browser, { classes: [main] }, output, built, async () => {});
    } finally {
      await browser.close();
    }
  } : undefined);
  const passed = result.compiled && (!main || result.passed) && !result.lint.errors &&
    (!values.strict || !result.lint.warnings);
  console.log(JSON.stringify({ ...result, rendered: main ? result.rendered : null, passed }, null, 2));
  if (!passed) process.exitCode = 1;
}

check().catch(error => {
  console.error(JSON.stringify({ error: error.message }));
  process.exitCode = 2;
});
