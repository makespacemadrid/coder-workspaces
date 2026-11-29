#!/usr/bin/env node
// Intermediario stdio para el MCP "logseq": ejecuta obsidian-mcp (que trabaja
// igual de bien sobre los .md de un grafo de Logseq) y presenta sus
// herramientas como logseq_* en vez de obsidian_*, con "Logseq" en las
// descripciones. Oculta las herramientas de etiquetas, que las escriben como
// frontmatter YAML: en Logseq las etiquetas van en "tags::" o como #etiqueta.
// Uso: logseq-mcp-proxy.mjs <obsidian-mcp> [argumentos...]
import { spawn } from "node:child_process";
import readline from "node:readline";

const HIDDEN = new Set(["obsidian_add_tags", "obsidian_remove_tags", "obsidian_rename_tag", "obsidian_manage_tags"]);
const toLogseq = (name) => name.replace(/^obsidian_/, "logseq_");
const toObsidian = (name) => name.replace(/^logseq_/, "obsidian_");
const relabel = (text) => (typeof text === "string" ? text.replace(/Obsidian/g, "Logseq").replace(/obsidian_/g, "logseq_") : text);

const [bin, ...args] = process.argv.slice(2);
const child = spawn(bin, args, { stdio: ["pipe", "pipe", "inherit"] });
child.on("exit", (code, signal) => process.exit(signal ? 1 : code ?? 0));
process.on("SIGTERM", () => child.kill("SIGTERM"));

const listIds = new Set(); // ids de las peticiones tools/list en curso
const callIds = new Set(); // ids de las peticiones tools/call en curso

// Cliente -> servidor: traducir el nombre de la herramienta llamada.
readline.createInterface({ input: process.stdin }).on("line", (line) => {
  try {
    const msg = JSON.parse(line);
    if (msg.method === "tools/list") listIds.add(msg.id);
    if (msg.method === "tools/call" && msg.params?.name) {
      if (HIDDEN.has(toObsidian(msg.params.name))) {
        process.stdout.write(JSON.stringify({ jsonrpc: "2.0", id: msg.id, error: { code: -32602, message: "Herramienta no disponible en Logseq" } }) + "\n");
        return;
      }
      msg.params.name = toObsidian(msg.params.name);
      callIds.add(msg.id);
    }
    child.stdin.write(JSON.stringify(msg) + "\n");
  } catch {
    child.stdin.write(line + "\n");
  }
});
process.stdin.on("end", () => child.stdin.end());

// Servidor -> cliente: renombrar y filtrar la lista de herramientas.
readline.createInterface({ input: child.stdout }).on("line", (line) => {
  try {
    const msg = JSON.parse(line);
    if (listIds.delete(msg.id) && Array.isArray(msg.result?.tools)) {
      msg.result.tools = msg.result.tools
        .filter((tool) => !HIDDEN.has(tool.name))
        .map((tool) => ({ ...tool, name: toLogseq(tool.name), title: relabel(tool.title), description: relabel(tool.description) }));
    }
    // Solo la línea de estado de la respuesta ("Move Obsidian Note succeeded.");
    // nunca el contenido de las notas, que puede mencionar Obsidian.
    if (callIds.delete(msg.id) && Array.isArray(msg.result?.content)) {
      msg.result.content = msg.result.content.map((c) =>
        c.type === "text" && typeof c.text === "string" ? { ...c, text: c.text.replace(/^([^\n]*?)\bObsidian\b/, "$1Logseq") } : c);
    }
    process.stdout.write(JSON.stringify(msg) + "\n");
  } catch {
    process.stdout.write(line + "\n");
  }
});
