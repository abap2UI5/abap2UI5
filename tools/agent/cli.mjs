import fs from "node:fs";
import path from "node:path";
import { parseArgs } from "node:util";
import { generate } from "./apps.mjs";

export function writeClasses(sources, dir) {
  const files = [];
  for (const [key, source] of Object.entries(sources)) {
    const base = path.join(dir, key + ".clas.");
    files.push([base + "abap", source], [base + "xml", `\uFEFF<?xml version="1.0" encoding="utf-8"?>
<abapGit version="v1.0.0" serializer="LCL_OBJECT_CLAS" serializer_version="v1.0.0">
 <asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
  <asx:values>
   <VSEOCLASS>
    <CLSNAME>${key.toUpperCase()}</CLSNAME>
    <LANGU>E</LANGU>
    <DESCRIPT>abap2UI5 application</DESCRIPT>
    <STATE>1</STATE>
    <CLSCCINCL>X</CLSCCINCL>
    <FIXPT>X</FIXPT>
    <UNICODE>X</UNICODE>
   </VSEOCLASS>
  </asx:values>
 </asx:abap>
</abapGit>
`]);
  }
  fs.mkdirSync(dir, { recursive: true });
  const existing = new Set(fs.readdirSync(dir).map(entry => entry.toLowerCase()));
  for (const [file] of files) {
    if (existing.has(path.basename(file))) throw new Error("Refusing to overwrite " + file);
  }
  for (const [file, content] of files) fs.writeFileSync(file, content, { flag: "wx" });
  return { files: files.map(([file]) => file) };
}

export async function run(topic, args) {
  const string = { type: "string" };
  const options = topic === "component" ? {} : { class: string, features: string,
    ...(topic === "context" ? { budget: string, json: { type: "boolean" } } : { out: string }) };
  const { values, positionals } = parseArgs({ args, options, allowPositionals: topic === "component" });
  let result;
  if (topic === "scaffold") {
    if (!values.class) throw new Error("Supply --class");
    result = writeClasses(generate(values.class, values.features ?? "hello"), values.out ?? "src");
  } else {
    const { component, context } = await import("./context.mjs");
    if (positionals.length > 1) throw new Error("Supply one component");
    if (topic === "component") result = await component(positionals[0]);
    else {
      result = context(values.features ?? "hello", values.class, Number(values.budget ?? 5000));
      if (!values.json) return process.stdout.write(result.content);
    }
  }
  console.log(JSON.stringify(result, null, 2));
}
