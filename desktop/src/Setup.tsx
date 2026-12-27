import { invoke } from "@tauri-apps/api/core";
import { type FormEvent, useState } from "react";
import "./setup.css";

interface Props {
  server: string;
  onConnect: (host: string) => void;
  onCancel: () => void;
}

/** Gives this widget a key that can only read the report, and installs the collector if it's missing. */
export function Setup({ server, onConnect, onCancel }: Props) {
  const [host, setHost] = useState(server);
  const [password, setPassword] = useState("");
  const [needsCollector, setNeedsCollector] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string>();

  async function submit(event: FormEvent) {
    event.preventDefault();
    setBusy(true);
    setError(undefined);
    try {
      if (needsCollector) await invoke("install_collector", { host, password });
      if (await invoke<boolean>("connect", { host, password })) return onConnect(host);
      setNeedsCollector(true);
    } catch (error) {
      setError(String(error));
    }
    setBusy(false);
  }

  const title = needsCollector ? "Install the collector?" : "Connect to your server";
  const progress = needsCollector ? "Installing, this can take a minute…" : "Connecting…";

  return (
    <main className="widget" data-tauri-drag-region="deep">
      <form className="setup" onSubmit={submit}>
        <strong role="status" title={error} data-error={error !== undefined}>
          {busy ? progress : (error ?? title)}
        </strong>
        {needsCollector ? (
          <p className="label">Adds a service that runs as root to read the sensors, and smartmontools if missing.</p>
        ) : (
          <input
            aria-label="Server"
            placeholder="user@server"
            value={host}
            onChange={(event) => setHost(event.target.value.trim())}
            autoCapitalize="off"
            autoCorrect="off"
            spellCheck={false}
            autoFocus
            required
          />
        )}
        <input
          type="password"
          aria-label="Password"
          placeholder={needsCollector ? "Password for sudo" : "Password, if you don't use a key"}
          value={password}
          onChange={(event) => setPassword(event.target.value)}
        />
        <footer>
          <span className="label">The password isn't saved</span>
          <button type="button" onClick={onCancel}>
            Cancel
          </button>
          <button disabled={busy}>{needsCollector ? "Install" : "Connect"}</button>
        </footer>
      </form>
    </main>
  );
}
