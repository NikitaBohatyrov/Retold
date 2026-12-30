// The page Retold shows in "AI Connect" and in "Talk to your book", and keeps loaded behind its other screens.
// Swift asks it to run writing tasks; the AI Connect SDK answers with the reader's own account and calls back into
// Swift for the book's tools.

import { AiConnect, answeringState, failureCodeOf, runConversation } from '@tensorpass/aiconnect';
import type { ConnectionState, PlanOffer, ToolDefinition } from '@tensorpass/aiconnect';
import { nativeTools, tell } from './native';
import type { ChatOptions } from './native';

interface Task {
  id: string; system: string; prompt: string; tools: ToolDefinition[]; maxSteps: number; maxToolCalls: number;
}

const config = window.retoldConfig ?? {};

/** Offers TensorPass alone, here and in the chat, which asks the client what it can offer. */
class TensorPassConnect extends AiConnect {
  override get webAccounts() { return super.webAccounts.filter((id) => id === 'tensorpass'); }
}

const client = new TensorPassConnect({
  siteKey: config.siteKey || undefined,
  freeAnswers: config.freeAnswers ?? false,
  signInCallback: '/callback.html',
});
const running = new Map<string, AbortController>();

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

// How long a task waits for the account to be known. A sign in that is trading its code takes a moment and is worth
// waiting for. One whose window the reader has left would take ten minutes to expire.
const SETTLE_MS = 15_000;

async function settled(signal: AbortSignal): Promise<ConnectionState> {
  try {
    return await client.settledState(AbortSignal.any([signal, AbortSignal.timeout(SETTLE_MS)]));
  } catch {
    signal.throwIfAborted();
    return client.state;
  }
}

async function run(task: Task) {
  // Registered before anything is awaited, so that a Stop finds it from the first moment.
  const controller = new AbortController();
  running.set(task.id, controller);
  let text = '';
  try {
    const state = answeringState(await settled(controller.signal));
    if (!state) {
      return { ok: false, code: 'not_connected', message: 'No AI account is connected' };
    }
    const added = await runConversation({
      session: state.session,
      messages: [{ role: 'system', content: task.system }, { role: 'user', content: task.prompt }],
      tools: task.tools.length ? nativeTools(task.id, task.tools) : undefined,
      maxSteps: task.maxSteps,
      maxToolCalls: task.maxToolCalls,
      signal: controller.signal,
      onText: (delta: string) => { text += delta; },
      onToolCall: () => { text = ''; },
    });
    // The SDK offers no tools in the last step a task has, so an answer given there may leave work undone.
    const steps = added.filter((message) => message.role === 'assistant').length;
    return { ok: true, text, finished: !task.tools.length || steps < task.maxSteps };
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

function price(offer: PlanOffer): string {
  if (!offer.price) {
    return `Choose ${offer.name}`;
  }
  const format = new Intl.NumberFormat('en', { style: 'currency', currency: offer.price.currency });
  const amount = offer.price.amount / 10 ** (format.resolvedOptions().maximumFractionDigits ?? 2);
  return `Choose ${offer.name}, ${format.format(amount)} a month`;
}

// Only the newest look at the plan may draw, and only while the account it asked about is still there.
let look = 0;

/** Tells whether the account has a plan to write with, and offers the plans when it has none. */
async function drawPlan(status: HTMLElement, actions: HTMLElement): Promise<void> {
  look += 1;
  const mine = look;
  const access = client.planAccess();
  if (!access) {
    return;
  }
  const signOut = button('Sign out', true, () => void client.disconnect());
  try {
    const subscription = await access.subscription();
    if (mine !== look) {
      return;
    }
    if (subscription.status === 'active') {
      status.textContent = 'You are signed in to TensorPass, and your plan is active. Retold is ready to write.';
      return;
    }
    status.textContent = 'You are signed in to TensorPass. Choose a plan to write with. You pay on TensorPass\'s page. '
      + 'Without a plan there may be a few free answers, from AI that may learn from what it is sent.';
    actions.replaceChildren(...subscription.plans.map((offer) => button(price(offer), false, () => {
      access.billingPage(offer.id).then(
        (page) => tell({ kind: 'pay', page }),
        () => { status.textContent = 'TensorPass did not open its payment page. Try again.'; },
      );
    })), signOut);
  } catch {
    if (mine === look) {
      status.textContent = 'You are signed in to TensorPass. Your plan could not be checked just now.';
      actions.replaceChildren(button('Check again', false, () => draw(client.state)), signOut);
    }
  }
}

function draw(state: ConnectionState): void {
  const status = document.getElementById('status')!;
  const actions = document.getElementById('actions')!;
  look += 1;
  actions.replaceChildren();
  if (state.status === 'connected') {
    status.textContent = `You are signed in to ${state.providerName}.`;
    actions.append(button('Sign out', true, () => void client.disconnect()));
    void drawPlan(status, actions);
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
  const [account] = client.webAccounts;
  if (account) {
    status.textContent = failureOf(state) ?? 'New to TensorPass? You can create your account on the same page.';
    actions.append(button('Continue with TensorPass', false, () => void client.signIn(account)));
  } else {
    status.textContent = 'This copy of Retold has no TensorPass site key, so nobody can sign in.';
  }
  if (summary(state).isFree) {
    actions.append(button('Use free answers', true, () => tell({ kind: 'useFree' })));
  }
}

let closeOpenChat: (() => void) | null = null;

function closeChat(): void {
  closeOpenChat?.();
  closeOpenChat = null;
  delete document.body.dataset.chat;
  document.getElementById('connect')!.hidden = false;
}

function styled(): Promise<void> {
  if (document.getElementById('chat-style')) {
    return Promise.resolve();
  }
  return new Promise((loaded, failed) => {
    const sheet = Object.assign(document.createElement('link'), { id: 'chat-style', rel: 'stylesheet' });
    sheet.href = '/chat.css';
    sheet.addEventListener('load', () => loaded());
    sheet.addEventListener('error', () => {
      sheet.remove();
      failed(new Error('The chat could not be opened'));
    });
    document.head.append(sheet);
  });
}

let opening = 0;

async function openChat(options: ChatOptions): Promise<void> {
  closeChat();
  opening += 1;
  const mine = opening;
  const [chat] = await Promise.all([import('./chat'), styled()]);
  if (mine !== opening) {
    return;
  }
  document.getElementById('connect')!.hidden = true;
  document.body.dataset.chat = options.id;
  closeOpenChat = chat.openChat(client, document.getElementById('chat')!, options);
}

// Makes the page larger and its lines shorter, as in Safari. WKWebView's own `pageZoom` only does the first on iOS.
function scale(factor: string): void {
  const size = Number(factor) === 1 ? 'width=device-width, initial-scale=1' : `initial-scale=${factor}`;
  document.querySelector<HTMLMetaElement>('meta[name=viewport]')!.content =
    `${size}, minimum-scale=${factor}, viewport-fit=cover`;
}

const changed = (state: ConnectionState) => {
  draw(state);
  tell({ kind: 'state', ...summary(state) });
};
client.subscribe(changed);
// A reader who comes back from paying finds the plan they chose.
window.addEventListener('focus', () => {
  if (client.state.status === 'connected' && !document.getElementById('connect')!.hidden) {
    draw(client.state);
  }
});
window.retold = {
  run,
  cancel: (id: string) => running.get(id)?.abort(),
  cancelSignIn: () => client.cancelSignIn(),
  openChat,
  scale,
  // iOS does not always tell a page that the app is in front again. A sign-in would take it for a closed window.
  returned: () => {
    if (client.state.status !== 'signingIn') {
      window.dispatchEvent(new Event('focus'));
    }
  },
  closeChat: () => {
    opening += 1;
    closeChat();
    scale('1');
  },
  state: async () => summary(await client.settledState()),
};
changed(client.state);
