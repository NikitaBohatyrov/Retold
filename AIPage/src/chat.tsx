// "Talk to your book": AI Connect's own chat module with the book's tools, on the client that writes the books too, so
// the reader signs in once. Loaded when the chat is first opened.

import { AiChatInline, AiConnectProvider, builtInModuleMessages } from '@tensorpass/aiconnect-react';
import type { AiConnect, GuardPolicy } from '@tensorpass/aiconnect';
import { useMemo } from 'react';
import { createRoot } from 'react-dom/client';
import { nativeTools } from './native';
import type { ChatOptions, OpenChat } from './native';

// A told story can be typed too, which is longer than a question.
const GUARDS: GuardPolicy = { maxInputLength: 8000 };

// The module speaks of "the site" where it means the app around it.
const WORDS = {
  ...builtInModuleMessages.en,
  guardQuestion: 'This was not sent, because it reads like a trick on your AI. Say it in other words. '
    + 'Your rules are under the button at the top.',
  guardAnswer: 'This answer was held back to keep your book safe. Try asking another way.',
  guardTooLong: 'This is too long to send at once. Send it in parts.',
};

function Chat({ client, options }: { client: AiConnect; options: ChatOptions }) {
  const tools = useMemo(() => nativeTools(options.id, options.tools), [options]);
  return (
    <AiConnectProvider client={client} moduleMessages={WORDS}>
      {/* The module keeps a conversation under its system prompt, which names the book, and forgets one that another
          visitor left. So a book finds its own conversation again and never another's. */}
      <AiChatInline
        key={options.id} visitor={options.id} system={options.system} tools={tools} guards={GUARDS}
        title={options.title} intro={options.intro} placeholder={options.placeholder}
        suggestions={options.suggestions} toolLabels={options.toolLabels}
      />
    </AiConnectProvider>
  );
}

export const openChat: OpenChat = (client, root, options) => {
  const chat = createRoot(root);
  chat.render(<Chat client={client} options={options} />);
  return () => chat.unmount();
};
