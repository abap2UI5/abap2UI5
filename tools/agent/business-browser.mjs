import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { exercise, launch, withBuild } from "../app-benchmark/grade.mjs";
import { generate } from "./apps.mjs";
import { recipes, play } from "./business.mjs";

const dir = fs.mkdtempSync(path.join(os.tmpdir(), "business-"));
try {
  const files = [];
  for (const { features, contract } of Object.values(recipes)) {
    for (const [key, code] of Object.entries(generate(contract.classes[0], features))) {
      const file = path.join(dir, key + ".clas.abap");
      fs.writeFileSync(file, code, { flag: "wx" });
      files.push(file);
    }
  }
  const report = await withBuild(files, async output => {
    const browser = await launch();
    try {
      for (const [id, { contract }] of Object.entries(recipes)) {
        const result = {};
        await exercise(browser, contract, output, result, page => play(page, contract));
        console.log(id, result.passed ? "PASS" : result.reason);
        if (!result.passed) process.exitCode = 1;
      }
    } finally { await browser.close(); }
  });
  if (!report.compiled || report.lint.errors) throw new Error(report.reason ?? JSON.stringify(report.lint));
} finally { fs.rmSync(dir, { recursive: true, force: true }); }
