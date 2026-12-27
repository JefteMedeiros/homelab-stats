import { listen } from "@tauri-apps/api/event";
import { useEffect, useState } from "react";

/** Shows where the widget will land. Its window is always there, under the widget, and stays empty until a drag. */
export function Outline() {
  const [visible, setVisible] = useState(false);

  useEffect(() => {
    const listening = listen<boolean>("outline", ({ payload }) => setVisible(payload));
    return () => void listening.then((stop) => stop());
  }, []);

  return visible && <div className="outline" />;
}
