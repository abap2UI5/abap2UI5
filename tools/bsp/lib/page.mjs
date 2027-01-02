// page.mjs - the BSP page format abapGit reads and writes, both ways.
//
// A BSP page is stored on the system as fixed-width lines of 255 characters,
// and abapGit serializes it back exactly like that: every line space-padded
// to 255, a longer line cut into 255-character chunks, LF line endings, no
// newline after the last line. Writing the same format is what makes a pull
// followed by a serialization produce no diff.
//
// The way back is lossy in three places, and all three are the system's, not
// this module's - the system stores the padded lines and nothing else:
//   - spaces at the end of a line are indistinguishable from the padding
//   - a line cut into chunks comes back as that many lines (which is why
//     app2bsp refuses a line over 255 characters instead of cutting it)
//   - whether the file ended with a newline; toFile ends every file with one

export const LINE_WIDTH = 255;

// What CL_O2_API_PAGES=>CREATE_NEW_PAGE accepts as a page name. Anything else
// is rejected with sy-subrc=2 (invalid_name), and abapGit then fails the
// import of the WHOLE BSP - a hyphen, as in Component-preload.js, is the
// common case.
export const VALID_PAGE_NAME = /^[A-Za-z0-9_./]+$/;

/** A text file as a BSP page. */
export function toPage(content) {
  const lines = content.split(/\r\n|\r|\n/);
  if (lines.length > 1 && lines[lines.length - 1] === "") {
    lines.pop();
  }
  const padded = [];
  for (const line of lines) {
    if (line.length <= LINE_WIDTH) {
      padded.push(line.padEnd(LINE_WIDTH));
    } else {
      for (let offset = 0; offset < line.length; offset += LINE_WIDTH) {
        padded.push(line.slice(offset, offset + LINE_WIDTH).padEnd(LINE_WIDTH));
      }
    }
  }
  return padded.join("\n");
}

/**
 * A BSP page as a text file: the padding off, one newline at the end. Any
 * line ending, as toPage reads it: in a CRLF checkout (core.autocrlf) the
 * "\r" at the end of a line hid the padding from the pattern, and the file
 * came back with every line 255 characters wide.
 */
export function toFile(page) {
  return page.split(/\r\n|\r|\n/).map(withoutPadding).join("\n") + "\n";
}

// The spaces at the end of a line, counted off - not / +$/, which tries
// every run of spaces in the line before it finds the one at the end
// (quadratic on a line that is mostly spaces, and a page line is).
function withoutPadding(line) {
  let end = line.length;
  while (end > 0 && line[end - 1] === " ") end -= 1;
  return line.slice(0, end);
}

/**
 * The file name abapGit gives a page: `<bsp>.wapa.<page>`, every "/" written
 * as "_-" and the page name lower-cased - with two exceptions, both of
 * zcl_abapgit_filename_logic=>object_to_file. The import looks the file up
 * under exactly this name, and stops the whole BSP when it is not there:
 *   - a name whose part after the FIRST dot is "properties" keeps its case
 *     (since abapGit 1.130): i18n/i18n_en_US.properties
 *   - a leading dot is not doubled: .gitkeep is `<bsp>.wapa.gitkeep`
 */
export function pageFileName(prefix, pageName) {
  const file = pageName.replace(/\//g, "_-");
  const keepsCase = file.slice(file.indexOf(".") + 1) === "properties";
  return prefix + (keepsCase ? file : file.toLowerCase()).replace(/^\./, "");
}
