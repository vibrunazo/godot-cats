/**
 * CLI helper for calling the local Affinity MCP server (configured at http://[::1]:6767/sse).
 *
 * Usage:
 *   node tools/affinity_mcp_call.mjs list-tools
 *   node tools/affinity_mcp_call.mjs call <tool_name> [json_args] [--args-file path.json] [--script-file path.js] [--save-image out.jpg]
 */

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';

const SDK_ROOT = path.join(
  os.homedir(),
  '.gemini',
  'config',
  'affinity-mcp',
  'node_modules'
);

const { Client } = await import(pathToFileURL(path.join(SDK_ROOT, '@modelcontextprotocol/sdk/dist/esm/client/index.js')).href);
const { SSEClientTransport } = await import(pathToFileURL(path.join(SDK_ROOT, '@modelcontextprotocol/sdk/dist/esm/client/sse.js')).href);
const { StreamableHTTPClientTransport } = await import(pathToFileURL(path.join(SDK_ROOT, '@modelcontextprotocol/sdk/dist/esm/client/streamableHttp.js')).href);
const { Agent, fetch: undiciFetch } = await import(pathToFileURL(path.join(SDK_ROOT, 'undici/index.js')).href);

const DEFAULT_URL = process.env.AFFINITY_MCP_URL || 'http://[::1]:6767/sse';

async function connectClient(rawUrl) {
  const agent = new Agent({ connect: { timeout: 5000 }, headersTimeout: 30000, bodyTimeout: 0 });
  const customFetch = (input, init = {}) => undiciFetch(input, { ...init, dispatcher: init.dispatcher || agent });
  const url = new URL(rawUrl);

  const client = new Client({ name: 'cats-affinity-cli', version: '1.0.0' }, { capabilities: {} });
  let transport = new SSEClientTransport(url, { fetch: customFetch, eventSourceInit: { fetch: customFetch } });
  try {
    await client.connect(transport);
    return { client, transport, agent };
  } catch (err) {
    await transport.close().catch(() => {});
    transport = new StreamableHTTPClientTransport(url, { fetch: customFetch });
    await client.connect(transport);
    return { client, transport, agent };
  }
}

async function main() {
  const args = process.argv.slice(2);
  const cmd = args[0];
  if (!cmd) {
    console.error('Usage: node tools/affinity_mcp_call.mjs list-tools | call <tool> [json] [--args-file f] [--script-file f] [--save-image f]');
    process.exit(2);
  }

  const { client, transport, agent } = await connectClient(DEFAULT_URL);
  try {
    if (cmd === 'list-tools') {
      const res = await client.listTools();
      console.log(JSON.stringify(res.tools.map((t) => ({ name: t.name, description: t.description })), null, 2));
      return;
    }

    if (cmd === 'call') {
      const toolName = args[1];
      let toolArgs = {};
      let saveImagePath = null;

      for (let i = 2; i < args.length; i += 1) {
        const a = args[i];
        if (a === '--args-file' && i + 1 < args.length) {
          toolArgs = JSON.parse(fs.readFileSync(args[++i], 'utf8'));
        } else if (a === '--script-file' && i + 1 < args.length) {
          toolArgs.script = fs.readFileSync(args[++i], 'utf8');
        } else if (a === '--save-image' && i + 1 < args.length) {
          saveImagePath = args[++i];
        } else if (!a.startsWith('-')) {
          toolArgs = JSON.parse(a);
        }
      }

      if (
        toolName !== 'list_sdk_documentation' &&
        !(toolName === 'read_sdk_documentation_topic' && toolArgs.filename === 'preamble')
      ) {
        await client.callTool({ name: 'read_sdk_documentation_topic', arguments: { filename: 'preamble' } });
      }

      const res = await client.callTool({ name: toolName, arguments: toolArgs });
      if (res.isError) {
        console.error('TOOL ERROR:');
      }
      for (const item of res.content || []) {
        if (item.type === 'text') {
          console.log(item.text);
        } else if (item.type === 'image') {
          if (saveImagePath) {
            fs.mkdirSync(path.dirname(path.resolve(saveImagePath)), { recursive: true });
            fs.writeFileSync(saveImagePath, Buffer.from(item.data, 'base64'));
            console.log(`Saved image (${item.mimeType}) -> ${saveImagePath}`);
          } else {
            console.log(`[image ${item.mimeType}, ${item.data.length} base64 chars]`);
          }
        } else {
          console.log(JSON.stringify(item));
        }
      }
      if (res.isError) {
        process.exit(1);
      }
      return;
    }

    console.error(`Unknown command: ${cmd}`);
    process.exit(2);
  } finally {
    await client.close().catch(() => {});
    await transport.close().catch(() => {});
    await agent.close().catch(() => {});
  }
}

main().catch((err) => {
  console.error(err?.stack || String(err));
  process.exit(1);
});
