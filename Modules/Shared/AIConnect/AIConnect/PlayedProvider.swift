import Foundation
import WebKit

#if DEBUG
extension AIConnectAssistant {
    /// The real page and the real AI Connect SDK with a made-up account, for `-mock` launches. Nothing it is asked
    /// leaves the phone. It knows a few questions about the sample book:
    /// one with "simpler" changes pages, one with "from now on" leaves a rule, "wait" takes until it is stopped, and
    /// "offline" and "credit" fail.
    public static func played() -> AIConnectAssistant {
        AIConnectAssistant(files: { try AIPageFiles.bundled(siteKey: "tpk_played") }, userScripts: [
            WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true),
        ])
    }

    private static let script = """
    localStorage.setItem('aiconnect:web-account', JSON.stringify({
      account: 'tensorpass', accessToken: 'played', refreshToken: 'played', expiresAt: Date.now() + 1e10
    }));
    navigator.sendBeacon = () => true;
    (() => {
      const lines = (events) => events.map((event) => 'data: ' + JSON.stringify(event) + '\\n\\n');
      const pause = (time, signal) => new Promise((done, stop) => {
        const timer = setTimeout(done, time);
        signal?.addEventListener('abort', () => { clearTimeout(timer); stop(signal.reason); });
      });
      const part = (delta, finish = null) =>
        ({ model: 'sample', choices: [{ index: 0, delta: { role: 'assistant', ...delta }, finish_reason: finish }] });
      const stream = (events, signal) => new Response(new ReadableStream({
        async start(out) {
          try {
            for (const line of [...lines(events), 'data: [DONE]\\n\\n']) {
              await pause(40, signal);
              out.enqueue(new TextEncoder().encode(line));
            }
            out.close();
          } catch (error) { out.error(error); }
        },
      }), { status: 200, headers: { 'content-type': 'text/event-stream' } });
      const say = (text) => [...text.match(/\\S+\\s*/g).map((word) => part({ content: word })), part({}, 'stop')];
      let calls = 0;
      const use = (...tools) => [part({ tool_calls: tools.map(([name, args], index) => ({
        index, id: 'call_' + (calls += 1), type: 'function', function: { name, arguments: JSON.stringify(args) },
      })) }, 'tool_calls')];
      const refuse = (status, message) =>
        new Response(JSON.stringify({ error: { message, code: status } }), { status });
      const simpler = [
        () => use(['read_outline', {}]),
        () => use(['read_passages', { ids: 'p-stairs,p-fog' }]),
        () => use(
          ['edit_passage', { id: 'p-stairs', text: 'My grandfather kept the light at Carrow Point. It had a hundred '
            + 'and twelve steps. We counted them out loud. If we stopped, he came looking.' }],
          ['remove_passage', { id: 'p-loaf' }]),
        () => say('I told the first pages in shorter sentences and took out the passage about the loaf.'),
      ];
      const rule = [
        () => use(['read_outline', {}]),
        () => use(['add_rule', { rule: 'Leave out family names.' }]),
        () => say('From now on I leave out family names. The rule stays with your book.'),
      ];
      const plain = [
        () => use(['read_outline', {}]),
        () => say('You tell of the lighthouse and of the bakery. **The winter with the boat** is not in the book yet.'
          + '\\n\\n- What did you do after the bakery?\\n- Who else lived at the harbour?'),
      ];
      window.fetch = async (input, init) => {
        if (String(input.url ?? input).endsWith('/subscription')) {
          return new Response(JSON.stringify({ status: 'active', plan: 'pro', levels: [], plans: [] }));
        }
        if (!String(input.url ?? input).endsWith('/chat/completions')) { return refuse(404, 'Not here'); }
        const messages = JSON.parse(init.body).messages;
        const asked = messages.findLastIndex((message) => message.role === 'user');
        const question = JSON.stringify(messages[asked].content).toLowerCase();
        const step = messages.slice(asked).filter((message) => message.role === 'assistant').length;
        await pause(700, init.signal);
        if (question.includes('offline')) { throw new TypeError('Load failed'); }
        if (question.includes('credit')) { return refuse(402, 'No credit left'); }
        if (question.includes('wait')) { await pause(600000, init.signal); }
        const script = question.includes('simpler') ? simpler : question.includes('from now on') ? rule : plain;
        return stream(script[Math.min(step, script.length - 1)](), init.signal);
      };
    })();
    """
}
#endif
