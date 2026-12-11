// Copies the sealed conformance corpus (../conformance) into the package:
// the corpus is the package's data, and npm packs only what lives under
// the package root. Byte-copied, never regenerated — the manifest in the
// repository seals it.
import { copyFileSync, mkdirSync } from "node:fs";

mkdirSync("conformance", { recursive: true });
for (const file of ["index.json", "manifest.json"]) {
  copyFileSync(new URL(`../conformance/${file}`, import.meta.url).pathname, `conformance/${file}`);
}
