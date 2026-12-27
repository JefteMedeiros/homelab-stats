export interface Point {
  x: number;
  y: number;
}

export interface Frame extends Point {
  width: number;
  height: number;
}

/**
 * The spacing of Apple's desktop widgets, measured on macOS 27.
 * A small widget is one cell; larger ones span cells and the gaps between them.
 */
const CELL = 164;
const GAP = 16;
const PITCH = CELL + GAP;

/**
 * The free grid position closest to `frame`, or undefined if none fits in `area`.
 * The grid lines up with the nearest widget, or with the top left of `area` when there are none.
 */
export function snap(frame: Frame, widgets: Frame[], area: Frame): Point | undefined {
  const anchor = closest(widgets, frame) ?? { x: area.x + GAP, y: area.y + GAP };
  const xs = positions(anchor.x, area.x, area.x + area.width - frame.width);
  const ys = positions(anchor.y, area.y, area.y + area.height - frame.height);
  const spots = xs.flatMap((x) => ys.map((y) => ({ x, y })));
  const free = spots.filter((spot) => !widgets.some((widget) => overlaps(widget, { ...frame, ...spot })));
  return closest(free, frame);
}

function positions(anchor: number, low: number, high: number) {
  const result = [];
  for (let at = anchor + Math.ceil((low - anchor) / PITCH) * PITCH; at <= high; at += PITCH) result.push(at);
  return result;
}

function closest<T extends Point>(points: T[], to: Point): T | undefined {
  const distance = (point: Point) => Math.hypot(point.x - to.x, point.y - to.y);
  return points.toSorted((a, b) => distance(a) - distance(b))[0];
}

function overlaps(a: Frame, b: Frame) {
  return a.x < b.x + b.width && b.x < a.x + a.width && a.y < b.y + b.height && b.y < a.y + a.height;
}
