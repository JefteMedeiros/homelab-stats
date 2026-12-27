import { getCurrentWindow } from "@tauri-apps/api/window";
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { App } from "./App";
import { Outline } from "./Outline";
import "./widget.css";

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    {getCurrentWindow().label === "outline" ? <Outline /> : <App />}
  </StrictMode>,
);
