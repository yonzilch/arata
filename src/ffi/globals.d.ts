// Ambient declarations for third-party browser globals that arata's FFI
// loads at runtime from configured asset URLs (see `[assets]` in
// `content/arata.toml`). Only the surface the FFI actually uses is declared.
//
// These globals are provided by classic script bundles, not ES modules, so
// they arrive untyped via `window` / `globalThis` at runtime. Keep these
// declarations in sync with the pinned CDN bundles.

interface ArataHljs {
  highlightElement(element: Element): void;
  getLanguage(language: string): unknown;
}

interface ArataMathJax {
  tex?: Record<string, unknown>;
  options?: Record<string, unknown>;
  startup?: Record<string, unknown>;
  typesetPromise?: () => Promise<void>;
}

interface ArataMermaidRenderResult {
  svg: string;
  bindFunctions?: (element: Element) => void;
}

interface ArataMermaid {
  initialize(config: Record<string, unknown>): void;
  render(id: string, source: string): Promise<ArataMermaidRenderResult>;
}

interface ArataArtPlayerInstance {
  on(event: string, handler: () => void): void;
  pause(): void;
  destroy(force?: boolean): void;
  playing?: unknown;
}

type ArataArtPlayerCtor = new (
  options: Record<string, unknown>,
) => ArataArtPlayerInstance;

interface ArataHlsInstance {
  loadSource(url: string): void;
  attachMedia(video: HTMLVideoElement): void;
  destroy(): void;
}

type ArataHlsCtor = new () => ArataHlsInstance;

interface ArataAsciinemaPlayerInstance {
  dispose(): void;
}

interface ArataAsciinemaPlayerModule {
  create(
    src: string,
    container: Element,
    opts?: Record<string, unknown>,
  ): ArataAsciinemaPlayerInstance;
}

interface ArataEChartsInstance {
  setOption(option: Record<string, unknown>): void;
  resize(): void;
  dispose(): void;
}

interface ArataEChartsModule {
  init(
    dom: Element,
    theme?: string | null,
    opts?: Record<string, unknown>,
  ): ArataEChartsInstance;
}

interface ArataTypedInstance {
  destroy(): void;
}

type ArataTypedCtor = new (
  target: Element,
  options: Record<string, unknown>,
) => ArataTypedInstance;

interface ArataGoatCounter {
  no_onload?: boolean;
  count?: (options: { path: string }) => void;
}

interface Window {
  hljs?: ArataHljs;
  MathJax?: ArataMathJax;
  mermaid?: ArataMermaid;
  Artplayer?: ArataArtPlayerCtor;
  Hls?: ArataHlsCtor;
  goatcounter?: ArataGoatCounter;
  AsciinemaPlayer?: ArataAsciinemaPlayerModule;
  echarts?: ArataEChartsModule;
  Typed?: ArataTypedCtor;
}

declare var hljs: ArataHljs | undefined;
