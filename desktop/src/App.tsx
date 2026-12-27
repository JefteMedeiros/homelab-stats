import { invoke } from "@tauri-apps/api/core";
import { Menu } from "@tauri-apps/api/menu";
import { type MouseEvent, useEffect, useState } from "react";
import { snapToGrid } from "./drag";
import { Setup } from "./Setup";
import { Widget } from "./Widget";

export function App() {
  const [server, setServer] = useState<string | null>();
  const [changing, setChanging] = useState(false);

  useEffect(() => {
    invoke<string | null>("server").then(setServer);
  }, []);

  async function showMenu(event: MouseEvent) {
    event.preventDefault();
    const menu = await Menu.new({
      items: [
        { text: "Change Server…", action: () => setChanging(true) },
        { text: "Quit Homelab Stats", action: () => invoke("quit") },
      ],
    });
    await menu.popup();
  }

  if (server === undefined) return null;
  if (server === null || changing) {
    return (
      <Setup
        server={server ?? ""}
        onConnect={(host) => {
          setServer(host);
          setChanging(false);
          if (!server) snapToGrid();
        }}
        onCancel={() => (server ? setChanging(false) : invoke("quit"))}
      />
    );
  }
  return (
    <div onContextMenu={showMenu}>
      <Widget />
    </div>
  );
}
