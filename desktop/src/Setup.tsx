import { invoke } from "@tauri-apps/api/core";
import { type FormEvent, useState } from "react";
import "./setup.css";

interface Props {
  server: string;
  onConnect: (host: string) => void;
  onCancel: () => void;
}

/** Asks for the password once, to give this widget a key that can only read the report. */
export function Setup({ server, onConnect, onCancel }: Props) {
  const [error, setError] = useState<string>();
  const [connecting, setConnecting] = useState(false);

  async function connect(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const form = new FormData(event.currentTarget);
    const host = String(form.get("host")).trim();
    setConnecting(true);
    setError(undefined);
    try {
      await invoke("connect", { host, password: form.get("password") });
      onConnect(host);
    } catch (error) {
      setError(String(error));
      setConnecting(false);
    }
  }

  return (
    <main className="widget" data-tauri-drag-region="deep">
      <form className="setup" onSubmit={connect}>
        <strong role="status" title={error} data-error={error !== undefined}>
          {connecting ? "Connecting…" : (error ?? "Connect to your server")}
        </strong>
        <input
          name="host"
          aria-label="Server"
          placeholder="user@server"
          defaultValue={server}
          autoCapitalize="off"
          autoCorrect="off"
          spellCheck={false}
          autoFocus
          required
        />
        <input name="password" type="password" aria-label="Password" placeholder="Password, if you don't use a key" />
        <footer>
          <span className="label">The password isn't saved</span>
          <button type="button" onClick={onCancel}>
            Cancel
          </button>
          <button disabled={connecting}>Connect</button>
        </footer>
      </form>
    </main>
  );
}
