// Builds the page into the app's resources. The bridge loads with the page, the chat only when it is opened. Both use
// one AI Connect client, so esbuild puts what they share in a chunk of its own.

import { build } from 'esbuild';
import { cp, mkdir, rm } from 'node:fs/promises';

const out = '../Modules/Shared/AIConnect/AIConnect/Resources/AIPage';
await rm(out, { recursive: true, force: true });
await mkdir(out, { recursive: true });
await build({
  entryPoints: ['src/bridge.ts', 'src/chat.tsx', 'src/chat.css', 'src/callback.ts'],
  outdir: out,
  bundle: true,
  splitting: true,
  format: 'esm',
  target: 'safari18',
  minify: true,
  jsx: 'automatic',
  define: { 'process.env.NODE_ENV': '"production"' },
  // The chat module can read PDFs and talk to MCP servers. Retold offers neither, and they are 2 MB.
  alias: Object.fromEntries(
    ['@tensorpass/aiconnect/mcp', 'pdfjs-dist', 'pdfjs-dist/build/pdf.worker.min.mjs']
      .map((name) => [name, './src/unused.ts']),
  ),
  logLevel: 'info',
});
for (const page of ['index.html', 'callback.html']) {
  await cp(`src/${page}`, `${out}/${page}`);
}
