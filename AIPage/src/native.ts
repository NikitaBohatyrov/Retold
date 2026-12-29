// What the page and Swift say to each other.

import type { AiConnect, ToolDefinition, ToolSource } from '@tensorpass/aiconnect';

interface NativeHandler { postMessage(body: unknown): Promise<unknown> }
interface Config { siteKey?: string; freeAnswers?: boolean }

declare global {
  interface Window {
    retoldConfig?: Config;
    webkit?: { messageHandlers?: { retoldTool?: NativeHandler; retoldEvent?: NativeHandler } };
    retold: unknown;
  }
}

/** The chat as Swift describes it (`AIChatPayload`). */
export interface ChatOptions {
  id: string;
  system: string;
  tools: ToolDefinition[];
  title: string;
  intro: string;
  placeholder: string;
  suggestions: string[];
  toolLabels: Record<string, string>;
}

export type OpenChat = (client: AiConnect, root: HTMLElement, options: ChatOptions) => () => void;

export function tell(event: Record<string, unknown>): void {
  void window.webkit?.messageHandlers?.retoldEvent?.postMessage(event);
}

// The book's tools. They run in Swift, for the writing task or the chat with this id. A call may take minutes there,
// so a Stop has to reach it as well.
export function nativeTools(owner: string, definitions: ToolDefinition[]): ToolSource {
  return {
    listTools: async () => definitions,
    callTool: async (name, args, options) => {
      const handler = window.webkit?.messageHandlers?.retoldTool;
      if (!handler) {
        throw new Error('Retold is not listening for tools');
      }
      // Unlike any other, also after the page was lost and loaded again. Swift finds a chat's calls by the owner.
      const call = `${owner}:${crypto.randomUUID()}`;
      const stop = () => tell({ kind: 'stopTool', call });
      options?.signal?.addEventListener('abort', stop, { once: true });
      try {
        return String(await handler.postMessage({ task: owner, call, name, arguments: JSON.stringify(args) }));
      } finally {
        options?.signal?.removeEventListener('abort', stop);
      }
    },
  };
}
