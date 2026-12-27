import { invoke } from "@tauri-apps/api/core";
import { emitTo } from "@tauri-apps/api/event";
import { availableMonitors, getCurrentWindow, LogicalPosition, type Monitor, Window } from "@tauri-apps/api/window";
import type { PointerEvent } from "react";
import { type Frame, type Point, snap } from "./grid";

const SIZE = { width: 344, height: 164 };
const LANDING_TIME = 180;

/** Moves the widget with the pointer, outlines where it will land, and lands it there. */
export async function startDrag(event: PointerEvent<HTMLElement>) {
  if (event.button !== 0) return;
  const surface: HTMLElement = event.currentTarget;
  const grab = { x: event.clientX, y: event.clientY };
  surface.setPointerCapture(event.pointerId);

  let target: Point | undefined;
  let wake = () => {};
  const drop = new AbortController();
  surface.addEventListener(
    "pointermove",
    (move) => {
      target = { x: move.screenX - grab.x, y: move.screenY - grab.y };
      wake();
    },
    { signal: drop.signal },
  );
  surface.addEventListener(
    "lostpointercapture",
    () => {
      drop.abort();
      wake();
    },
    { once: true },
  );

  const [outline, findSpot] = await Promise.all([Window.getByLabel("outline"), spotFinder()]);
  let position: Point | undefined;
  let spot: Point | undefined;
  // One move at a time, always to the newest position, so that a slow one can't pile up others.
  while (target || !drop.signal.aborted) {
    if (!target) {
      await new Promise<void>((resolve) => (wake = resolve));
      continue;
    }
    position = target;
    target = undefined;
    await moveTo(position);
    spot = findSpot(position);
    if (spot) await outline?.setPosition(new LogicalPosition(spot.x, spot.y));
    await emitTo("outline", "outline", spot !== undefined);
  }

  if (!position) return;
  if (spot) await glide(position, spot);
  await emitTo("outline", "outline", false);
  await invoke("save_position");
}

/** Puts the widget on the grid without a drag, for its first time on the desktop. */
export async function snapToGrid() {
  const window = getCurrentWindow();
  const position = (await window.outerPosition()).toLogical(await window.scaleFactor());
  const spot = (await spotFinder())(position);
  if (spot) await glide(position, spot);
  await invoke("save_position");
}

async function spotFinder() {
  const [widgets, monitors] = await Promise.all([invoke<Frame[]>("apple_widgets"), availableMonitors()]);
  const areas = monitors.map(workArea);
  return (position: Point) => {
    const center = { x: position.x + SIZE.width / 2, y: position.y + SIZE.height / 2 };
    const area = areas.find((area) => contains(area, center)) ?? areas[0];
    return area && snap({ ...position, ...SIZE }, widgets, area);
  };
}

function workArea({ workArea, scaleFactor }: Monitor): Frame {
  return { ...workArea.position.toLogical(scaleFactor), ...workArea.size.toLogical(scaleFactor) };
}

function contains(area: Frame, { x, y }: Point) {
  return x >= area.x && x < area.x + area.width && y >= area.y && y < area.y + area.height;
}

async function glide(from: Point, to: Point) {
  const start = performance.now();
  for (let progress = 0; progress < 1; ) {
    progress = Math.min((performance.now() - start) / LANDING_TIME, 1);
    const eased = 1 - (1 - progress) ** 3;
    await moveTo({ x: from.x + (to.x - from.x) * eased, y: from.y + (to.y - from.y) * eased });
    await new Promise(requestAnimationFrame);
  }
}

function moveTo({ x, y }: Point) {
  return getCurrentWindow().setPosition(new LogicalPosition(x, y));
}
