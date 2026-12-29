// The page Retold shows in "Connect your AI" and keeps loaded behind its own screens. Swift asks it to run one
// writing task at a time; the AI Connect SDK answers with the reader's own account and calls back into Swift for
// the book's tools. No key, prompt or book content is stored here.

import { AiConnect, answeringState, failureCodeOf, runConversation } from '@tensorpass/aiconnect';
import type { ConnectionState, ToolDefinition, ToolSource, WebAccountId } from '@tensorpass/aiconnect';

interface NativeHandler { postMessage(body: unknown): Promise<unknown> }
interface Task {
  id: string; system: string; prompt: string; tools: ToolDefinition[]; maxSteps: number; maxToolCalls: number;
}
interface Config { siteKey?: string; freeAnswers?: boolean }

declare global {
  interface Window {
    retoldConfig?: Config;
    webkit?: { messageHandlers?: { retoldTool?: NativeHandler; retoldEvent?: NativeHandler } };
    retold: unknown;
  }
}

const config = window.retoldConfig ?? {};
const client = new AiConnect({
  siteKey: config.siteKey || undefined,
  freeAnswers: config.freeAnswers ?? false,
  signInCallback: '/callback.html',
});
const running = new Map<string, AbortController>();

function tell(event: Record<string, unknown>): void {
  void window.webkit?.messageHandlers?.retoldEvent?.postMessage(event);
}

function failureOf(state: ConnectionState): string | null {
  if (state.status === 'error') {
    return state.message;
  }
  return state.status === 'noWallet' ? state.signInFailure?.message ?? null : null;
}

function summary(state: ConnectionState) {
  const answering = answeringState(state);
  return {
    status: state.status,
    canAnswer: answering !== null,
    provider: answering?.providerName ?? null,
    isFree: state.status !== 'connected' && answering !== null,
    message: failureOf(state),
  };
}

function nativeTools(taskID: string, definitions: ToolDefinition[]): ToolSource {
  return {
    listTools: async () => definitions,
    callTool: async (name: string, args: Record<string, unknown>) => {
      const handler = window.webkit?.messageHandlers?.retoldTool;
      if (!handler) {
        throw new Error('Retold is not listening for tools');
      }
      return String(await handler.postMessage({ task: taskID, name, arguments: JSON.stringify(args) }));
    },
  };
}

async function run(task: Task) {
  const state = answeringState(await client.settledState());
  if (!state) {
    return { ok: false, code: 'not_connected', message: 'No AI account is connected' };
  }
  const controller = new AbortController();
  running.set(task.id, controller);
  let text = '';
  try {
    await runConversation({
      session: state.session,
      messages: [{ role: 'system', content: task.system }, { role: 'user', content: task.prompt }],
      tools: task.tools.length ? nativeTools(task.id, task.tools) : undefined,
      maxSteps: task.maxSteps,
      maxToolCalls: task.maxToolCalls,
      signal: controller.signal,
      onText: (delta: string) => { text += delta; },
      onToolCall: () => { text = ''; },
    });
    return { ok: true, text };
  } catch (error) {
    return {
      ok: false,
      code: controller.signal.aborted ? 'cancelled' : failureCodeOf(error) ?? 'failed',
      message: error instanceof Error ? error.message : String(error),
    };
  } finally {
    running.delete(task.id);
  }
}

function button(title: string, plain: boolean, action: () => void): HTMLButtonElement {
  const element = document.createElement('button');
  element.textContent = title;
  element.classList.toggle('plain', plain);
  element.addEventListener('click', action);
  return element;
}

const NAMES: Record<WebAccountId, string> = { openrouter: 'OpenRouter', tensorpass: 'TensorPass' };

function draw(state: ConnectionState): void {
  const status = document.getElementById('status')!;
  const actions = document.getElementById('actions')!;
  actions.replaceChildren();
  if (state.status === 'connected') {
    status.textContent = `Connected to ${state.providerName}.`;
    actions.append(button('Sign out', true, () => void client.disconnect()));
    return;
  }
  if (state.status === 'signingIn') {
    status.textContent = 'Waiting for you to sign in…';
    actions.append(button('Cancel', true, () => client.cancelSignIn()));
    return;
  }
  if (state.status === 'checking') {
    status.textContent = 'Checking your connection…';
    return;
  }
  status.textContent = failureOf(state)
    ?? 'You sign in on their page. Retold never sees your password, and only text leaves this device.';
  for (const id of client.webAccounts) {
    actions.append(button(`Continue with ${NAMES[id]}`, false, () => void client.signIn(id)));
  }
  if (summary(state).isFree) {
    actions.append(button('Use free answers', true, () => tell({ kind: 'useFree' })));
  }
}

const changed = (state: ConnectionState) => {
  draw(state);
  tell({ kind: 'state', ...summary(state) });
};
client.subscribe(changed);
window.retold = {
  run,
  cancel: (id: string) => running.get(id)?.abort(),
  state: async () => summary(await client.settledState()),
};
changed(client.state);
