/**
 * 인당얼마 — 앱인토스(Apps in Toss) WebView 브리지.
 *
 * Flutter 웹 빌드(`PLATFORM=toss`)는 Dart에서 직접 npm 모듈을 부를 수 없어,
 * 이 파일을 esbuild로 IIFE 번들(`toss_bridge.js`)로 묶어 `window.IndangTossBridge`로
 * 노출한다. Dart 쪽(`app/lib/core/toss/toss_bridge_web.dart`)은 이 전역 객체만 부른다.
 *
 * - 배너 광고: `Ads.initializeBanner` → `Ads.attachBanner` (SDK 3.x의 도메인 API.
 *   `TossAds.attachBanner`는 같은 함수의 deprecated 별칭이라 쓰지 않는다.)
 *   토스 앱 5.241.0 미만에서는 API가 없어 빈 화면이 남을 수 있으므로 버전을 먼저 확인하고,
 *   광고를 못 붙이거나 재고가 없으면(`onNoFill`·`onAdFailedToRender`) 광고 영역을 바로 숨긴다.
 * - 기기 저장: `File.saveBase64` (토스 WebView의 iOS는 blob: 다운로드를 막는다).
 * - 공유: `Share.sendMessage` (앱인토스는 카카오톡 공유 SDK를 막고 자체 공유 시트를 쓴다).
 * - 클립보드: `Clipboard.setText` / `Clipboard.getText` (권한 동의 흐름 포함).
 * - 사진: `openCamera`(카메라) / `fetchAlbumPhotos`(앨범)에 `base64: true, maxWidth: 1600`을
 *   요청해 `data:` URI를 base64·MIME으로 풀어 돌려준다. 이때 공백·줄바꿈은 걷어 내고,
 *   브라우저가 사진을 읽을 수 있으면 캔버스로 최대 변 1600px·품질 0.88의 표준 JPEG로 다시
 *   인코딩한다(HEIC·PNG·EXIF 회전을 원천 차단, 로드 실패 시 원본으로 폴백). 토스 WebView
 *   밖이거나 지원하지 않으면 `unsupported`를 돌려줘 Dart가 기존 `image_picker`로 물러나게 한다.
 *
 * 토스 앱 밖(일반 브라우저 미리보기)에서는 SDK 상수(`window.__appsInTossConstants`)가 없어
 * `isSupported()`조차 던지므로, 모든 호출을 try/catch로 감싸고 "미지원"을 돌려준다.
 * 단 `?aitPreview=1` 쿼리가 있으면 배너 자리만 레이아웃 확인용 자리표시로 그린다.
 */
import {
  Ads,
  Clipboard,
  Environment,
  File,
  Share,
  fetchAlbumPhotos,
  openCamera,
} from '@apps-in-toss/web-framework';

type BannerState = 'rendered' | 'hidden';
type ShareResult = 'shared' | 'unsupported' | 'failed';
type SaveResult = 'saved' | 'unsupported';
type ImagePickSource = 'camera' | 'album';
type ImagePickStatus =
  | 'picked'
  | 'cancelled'
  | 'unsupported'
  | 'camera-denied'
  | 'photos-denied'
  | 'failed';

interface ImagePickResult {
  status: ImagePickStatus;
  base64?: string;
  mimeType?: string;
}

interface AttachBannerParams {
  /** 앱인토스 콘솔에서 발급한 광고 그룹 ID. 개발 단계에는 `ait-ad-test-banner-id`. */
  adGroupId: string;
  /** Flutter가 비워 둔 아래쪽 안전영역(px). DOM 배너 컨테이너의 아래 여백과 맞춘다. */
  bottomInset: number;
  /** 광고가 그려졌는지(`rendered`) / 못 붙였는지(`hidden`)를 Dart에 알린다. */
  onStateChange?: (state: BannerState, reason: string) => void;
}

interface IndangTossBridge {
  readonly version: number;
  attachBanner(params: AttachBannerParams): void;
  updateBannerInset(bottomInset: number): void;
  detachBanner(): void;
  saveImage(base64: string, fileName: string, mimeType: string): Promise<SaveResult>;
  shareMessage(message: string): Promise<ShareResult>;
  copyText(text: string): Promise<boolean>;
  readText(): Promise<string | null>;
  supportsImagePick(): boolean;
  pickImage(source: ImagePickSource): Promise<ImagePickResult>;
}

declare global {
  interface Window {
    IndangTossBridge?: IndangTossBridge;
  }
}

/** 배너 광고 컨테이너의 DOM id — `Ads.attachBanner`의 target. 내부는 비워 둔다. */
const BANNER_ID = 'indang-toss-banner';
const BANNER_SHELL_ID = 'indang-toss-banner-shell';

/** 문구형(리스트형) 배너의 기본 높이(px). Flutter `TossBannerController.bannerHeight`와 같다. */
const BANNER_HEIGHT = 88;

/** 배너 API 최소 토스 앱 버전. 이보다 낮으면 API가 없어 빈 영역만 남는다. */
const MIN_BANNER_APP_VERSION = '5.241.0';

/** 일반 브라우저에서 배너 자리 레이아웃만 확인할 때 쓰는 쿼리(`?aitPreview=1`). */
const PREVIEW_QUERY = 'aitPreview';

let stateCallback: AttachBannerParams['onStateChange'] | null = null;
let bannerHandle: { destroy: () => void } | null = null;
let shellElement: HTMLDivElement | null = null;
let targetElement: HTMLDivElement | null = null;

/** attach/detach 세대 번호 — 늦게 도착한 예전 콜백이 지금 상태를 덮지 않게 한다. */
let generation = 0;

function isTossRuntime(): boolean {
  try {
    if (typeof window === 'undefined') {
      return false;
    }
    const constants = (window as unknown as { __appsInTossConstants?: unknown }).__appsInTossConstants;
    return typeof constants === 'object' && constants !== null;
  } catch {
    return false;
  }
}

function isPreviewRequested(): boolean {
  try {
    return new URLSearchParams(window.location.search).get(PREVIEW_QUERY) === '1';
  } catch {
    return false;
  }
}

function clampInset(value: number): number {
  const numeric = Number.isFinite(value) ? Math.round(value) : 0;
  return Math.max(0, Math.min(200, numeric));
}

function versionBelow(current: string, minimum: string): boolean {
  const parse = (value: string): number[] =>
    value
      .split('-')[0]
      .split('.')
      .map((part) => Number.parseInt(part, 10))
      .map((part) => (Number.isFinite(part) ? part : 0));
  const a = parse(current);
  const b = parse(minimum);
  for (let i = 0; i < Math.max(a.length, b.length); i += 1) {
    const left = a[i] ?? 0;
    const right = b[i] ?? 0;
    if (left !== right) {
      return left < right;
    }
  }
  return false;
}

function notify(state: BannerState, reason: string): void {
  try {
    stateCallback?.(state, reason);
  } catch {
    // Dart 콜백 오류가 배너·앱 동작을 막지 않게 삼킨다.
  }
}

function removeBannerDom(): void {
  if (bannerHandle) {
    try {
      bannerHandle.destroy();
    } catch {
      // SDK가 이미 정리한 경우도 있어 무시한다.
    }
    bannerHandle = null;
  }
  document.getElementById(BANNER_ID)?.remove();
  document.getElementById(BANNER_SHELL_ID)?.remove();
  shellElement = null;
  targetElement = null;
}

/**
 * 화면 맨 아래에 고정된 배너 자리(쉘 + 빈 타깃)를 만든다.
 *
 * - 쉘: `position: fixed; bottom: 0; width: 100%`, 높이 88px + 아래 안전영역(px).
 * - 타깃: `width: 100%; height: 88px`(문구형 고정 배너 가이드)이고 내부는 비운다.
 *   `Ads.attachBanner`는 이 타깃에 광고 DOM을 직접 붙인다.
 */
function createBannerShell(bottomInset: number): { shell: HTMLDivElement; target: HTMLDivElement } {
  removeBannerDom();

  const shell = document.createElement('div');
  shell.id = BANNER_SHELL_ID;
  shell.style.cssText = [
    'position:fixed',
    'left:0',
    'right:0',
    'bottom:0',
    'width:100%',
    'z-index:2147483647',
    'background:#FFFFFF',
    'box-sizing:content-box',
    `padding-bottom:${clampInset(bottomInset)}px`,
  ].join(';');

  const target = document.createElement('div');
  target.id = BANNER_ID;
  target.style.cssText = ['width:100%', `height:${BANNER_HEIGHT}px`, 'box-sizing:border-box'].join(';');

  shell.appendChild(target);
  document.body.appendChild(shell);
  shellElement = shell;
  targetElement = target;
  return { shell, target };
}

/** `?aitPreview=1` — SDK를 못 쓰는 브라우저에서 배너가 들어갈 자리를 눈으로만 확인한다. */
function renderPreview(target: HTMLDivElement): void {
  target.style.cssText = [
    'box-sizing:border-box',
    `height:${BANNER_HEIGHT}px`,
    'display:flex',
    'align-items:center',
    'justify-content:space-between',
    'gap:12px',
    'padding:0 18px',
    'border-top:1px solid #E5E8EB',
    'background:#FFFFFF',
    'color:#191F28',
    'font-family:-apple-system,BlinkMacSystemFont,"Apple SD Gothic Neo","Malgun Gothic",sans-serif',
    'pointer-events:none',
    'user-select:none',
  ].join(';');

  const text = document.createElement('div');
  text.innerHTML =
    '<div style="font-size:11px;font-weight:700;letter-spacing:.2px;color:#8B95A1">Ad · 미리보기</div>' +
    `<div style="margin-top:3px;font-size:14px;font-weight:700">토스 배너 광고 자리 (${BANNER_HEIGHT}px)</div>`;

  const badge = document.createElement('div');
  badge.textContent = '광고 영역';
  badge.style.cssText = [
    'flex:none',
    'padding:6px 10px',
    'border-radius:10px',
    'background:#F2F4F6',
    'font-size:11px',
    'font-weight:700',
    'color:#8B95A1',
  ].join(';');

  target.appendChild(text);
  target.appendChild(badge);
}

function bannerSupported(): boolean {
  if (!isTossRuntime()) {
    return false;
  }
  try {
    // 5.241.0 미만은 배너 API가 없어 빈 화면이 남을 수 있다 — 버전을 먼저 확인한다.
    try {
      const version = Environment.tossAppVersion;
      if (typeof version === 'string' && version.length > 0 && versionBelow(version, MIN_BANNER_APP_VERSION)) {
        return false;
      }
    } catch {
      // 버전을 못 읽으면 SDK의 isSupported() 판정에 맡긴다.
    }
    return Ads.initializeBanner.isSupported() === true && Ads.attachBanner.isSupported() === true;
  } catch {
    return false;
  }
}

function attachBanner({ adGroupId, bottomInset, onStateChange }: AttachBannerParams): void {
  const token = ++generation;
  stateCallback = onStateChange ?? null;
  removeBannerDom();

  const id = (adGroupId ?? '').trim();
  if (!id) {
    notify('hidden', 'missing-ad-group-id');
    return;
  }

  if (!bannerSupported()) {
    if (isPreviewRequested()) {
      const { target } = createBannerShell(bottomInset);
      renderPreview(target);
      notify('rendered', 'preview');
      return;
    }
    notify('hidden', 'unsupported');
    return;
  }

  const { target } = createBannerShell(bottomInset);
  try {
    Ads.initializeBanner({
      callbacks: {
        onInitialized: () => {
          if (token !== generation) {
            return;
          }
          try {
            bannerHandle = Ads.attachBanner(id, target, {
              // 앱은 라이트 모드 고정 — 기기 다크 모드와 무관하게 밝은 배너를 쓴다.
              theme: 'light',
              tone: 'blackAndWhite',
              variant: 'expanded',
              callbacks: {
                onAdRendered: () => {
                  if (token === generation) {
                    notify('rendered', 'rendered');
                  }
                },
                onNoFill: () => {
                  if (token === generation) {
                    removeBannerDom();
                    notify('hidden', 'no-fill');
                  }
                },
                onAdFailedToRender: (payload) => {
                  if (token === generation) {
                    removeBannerDom();
                    notify('hidden', `failed:${payload?.error?.code ?? 'unknown'}`);
                  }
                },
              },
            });
          } catch {
            if (token === generation) {
              removeBannerDom();
              notify('hidden', 'attach-error');
            }
          }
        },
        onInitializationFailed: () => {
          if (token === generation) {
            removeBannerDom();
            notify('hidden', 'init-failed');
          }
        },
      },
    });
  } catch {
    removeBannerDom();
    notify('hidden', 'exception');
  }
}

function updateBannerInset(bottomInset: number): void {
  if (shellElement) {
    shellElement.style.paddingBottom = `${clampInset(bottomInset)}px`;
  }
}

function detachBanner(): void {
  generation += 1;
  stateCallback = null;
  removeBannerDom();
}

async function saveImage(base64: string, fileName: string, mimeType: string): Promise<SaveResult> {
  if (!isTossRuntime()) {
    return 'unsupported';
  }
  let supported = false;
  try {
    supported = File.saveBase64.isSupported() === true;
  } catch {
    supported = false;
  }
  if (!supported) {
    return 'unsupported';
  }
  // 저장 실패(권한·OS 오류)는 그대로 던져 Dart가 "저장하지 못했어요"를 띄우게 한다.
  await File.saveBase64({ data: base64, fileName, mimeType });
  return 'saved';
}

async function shareMessage(message: string): Promise<ShareResult> {
  if (!isTossRuntime()) {
    return 'unsupported';
  }
  try {
    await Share.sendMessage({ message });
    return 'shared';
  } catch (error) {
    const code =
      (error as { code?: string; name?: string } | null)?.code ??
      (error as { name?: string } | null)?.name ??
      '';
    if (code === 'UNSUPPORTED_APP_VERSION' || code === 'UNSUPPORTED_OS_VERSION') {
      return 'unsupported';
    }
    return 'failed';
  }
}

async function copyText(text: string): Promise<boolean> {
  if (!isTossRuntime()) {
    return false;
  }
  try {
    await Clipboard.setText(text);
    return true;
  } catch {
    return false;
  }
}

async function readText(): Promise<string | null> {
  if (!isTossRuntime()) {
    return null;
  }
  try {
    return await Clipboard.getText();
  } catch {
    return null;
  }
}

/** 카메라·앨범 SDK를 부를 수 있는 환경인지(토스 WebView 안인지). */
function imagePickSupported(): boolean {
  if (!isTossRuntime()) {
    return false;
  }
  try {
    return (
      typeof window !== 'undefined' &&
      (window as unknown as { ReactNativeWebView?: unknown }).ReactNativeWebView != null &&
      typeof openCamera === 'function' &&
      typeof fetchAlbumPhotos === 'function'
    );
  } catch {
    return false;
  }
}

/** `data:image/jpeg;base64,...` 또는 순수 base64를 `{ base64, mimeType }`으로 나눈다. */
function splitDataUri(dataUri: string): { base64: string; mimeType: string } | null {
  if (typeof dataUri !== 'string' || dataUri.length === 0) {
    return null;
  }
  const match = /^data:([^;,]+)?(;base64)?,(.*)$/s.exec(dataUri);
  if (match) {
    const mimeType = (match[1] || 'image/jpeg').trim().toLowerCase();
    return { base64: cleanBase64(match[3] ?? ''), mimeType };
  }
  // 접두어 없이 base64 원문만 오는 경우도 JPEG로 보고 받는다.
  return { base64: cleanBase64(dataUri), mimeType: 'image/jpeg' };
}

/** base64 원문에서 줄바꿈·공백을 걷어 낸다. iOS WebView가 줄을 나눠 보내도 깨지지 않게. */
function cleanBase64(value: string): string {
  return value.replace(/\s+/g, '');
}

/** 고른 사진을 다시 인코딩할 때의 최대 변(px)과 JPEG 품질. */
const NORMALIZED_IMAGE_MAX_SIDE = 1600;
const NORMALIZED_IMAGE_JPEG_QUALITY = 0.88;

type PickedImagePayload = { base64: string; mimeType: string };

/** base64 원문을 Blob으로 되돌린다. 깨진 값이면 null. */
function base64ToBlob(base64: string, mimeType: string): Blob | null {
  try {
    const binary = atob(base64);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i += 1) {
      bytes[i] = binary.charCodeAt(i);
    }
    return new Blob([bytes], { type: mimeType });
  } catch {
    return null;
  }
}

/** object URL을 `<img>`로 읽어 디코딩이 끝나면 이미지를 돌려준다. */
function loadImageElement(url: string): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const image = new Image();
    image.onload = () => resolve(image);
    image.onerror = () => reject(new Error('image-load-failed'));
    image.src = url;
  });
}

/**
 * 고른 사진을 표준 JPEG로 다시 인코딩한다: 최대 변 1600px, 품질 0.88.
 *
 * 토스 앱 iOS WebView는 HEIC·PNG·EXIF 회전이 섞인 data URI를 돌려줄 수 있어 그대로
 * 프록시에 넘기면 형식이 어긋나기 쉽다. 브라우저가 사진을 읽을 수 있으면 캔버스에 그려
 * 흰 배경의 표준 JPEG로 다시 저장하고, 읽지 못하면(환경 제약) 들어온 원본을 그대로 쓴다.
 */
async function normalizePickedImage(
  parsed: PickedImagePayload,
): Promise<PickedImagePayload> {
  if (typeof document === 'undefined' || typeof Image === 'undefined') {
    return parsed;
  }
  const blob = base64ToBlob(parsed.base64, parsed.mimeType);
  if (!blob) {
    return parsed;
  }
  let objectUrl = '';
  try {
    objectUrl = URL.createObjectURL(blob);
    const image = await loadImageElement(objectUrl);
    const width = image.naturalWidth || image.width;
    const height = image.naturalHeight || image.height;
    if (width <= 0 || height <= 0) {
      return parsed;
    }
    const scale = Math.min(1, NORMALIZED_IMAGE_MAX_SIDE / Math.max(width, height));
    const targetWidth = Math.max(1, Math.round(width * scale));
    const targetHeight = Math.max(1, Math.round(height * scale));
    const canvas = document.createElement('canvas');
    canvas.width = targetWidth;
    canvas.height = targetHeight;
    const context = canvas.getContext('2d');
    if (!context) {
      return parsed;
    }
    // 투명한 PNG를 JPEG로 바꿀 때 검게 나오지 않게 흰 배경을 먼저 깐다.
    context.fillStyle = '#FFFFFF';
    context.fillRect(0, 0, targetWidth, targetHeight);
    context.imageSmoothingEnabled = true;
    context.imageSmoothingQuality = 'high';
    context.drawImage(image, 0, 0, targetWidth, targetHeight);
    const dataUrl = canvas.toDataURL('image/jpeg', NORMALIZED_IMAGE_JPEG_QUALITY);
    const normalized = splitDataUri(dataUrl);
    if (
      !normalized ||
      normalized.base64.length === 0 ||
      normalized.mimeType !== 'image/jpeg'
    ) {
      return parsed;
    }
    return normalized;
  } catch {
    return parsed;
  } finally {
    if (objectUrl) {
      try {
        URL.revokeObjectURL(objectUrl);
      } catch {
        // 정리 실패는 사진 선택 결과에 영향을 주지 않는다.
      }
    }
  }
}

function errorFields(error: unknown): { code: string; name: string; message: string } {
  const value = (error ?? {}) as { code?: unknown; name?: unknown; message?: unknown };
  return {
    code: typeof value.code === 'string' ? value.code : '',
    name: typeof value.name === 'string' ? value.name : '',
    message: typeof value.message === 'string' ? value.message : '',
  };
}

function isCancelFailure(error: unknown): boolean {
  const { code, name, message } = errorFields(error);
  return /cancel/i.test(code) || /cancel/i.test(name) || /취소/.test(message);
}

function isUnsupportedFailure(error: unknown): boolean {
  const { code, name, message } = errorFields(error);
  return (
    /UNSUPPORTED/i.test(code) ||
    /UNSUPPORTED/i.test(name) ||
    /UNSUPPORTED/i.test(message) ||
    /웹뷰 환경|ReactNativeWebView|토스 앱 안에서만|지원하지/.test(message)
  );
}

function isPermissionFailure(error: unknown): boolean {
  const { code, name, message } = errorFields(error);
  return /permission/i.test(code) || /permission/i.test(name) || /권한/.test(message);
}

/** 카메라·앨범 SDK로 사진 한 장을 `base64`·`mimeType`으로 돌려준다. */
async function pickImage(source: ImagePickSource): Promise<ImagePickResult> {
  if (source !== 'camera' && source !== 'album') {
    return { status: 'failed' };
  }
  if (!imagePickSupported()) {
    return { status: 'unsupported' };
  }
  const options = { base64: true, maxWidth: 1600 };
  try {
    let dataUri = '';
    if (source === 'camera') {
      const image = await openCamera(options);
      dataUri = image?.dataUri ?? '';
    } else {
      // 앨범은 한 장만 고른다(영수증 1장). 취소하면 빈 배열이 온다.
      const photos = await fetchAlbumPhotos({ ...options, maxCount: 1 });
      const first = Array.isArray(photos) && photos.length > 0 ? photos[0] : null;
      dataUri = first?.dataUri ?? '';
    }
    const parsed = splitDataUri(dataUri);
    if (!parsed || parsed.base64.length === 0) {
      return { status: 'cancelled' };
    }
    // 표준 JPEG로 정규화한 뒤 넘긴다(실패하면 원본 그대로).
    const normalized = await normalizePickedImage(parsed);
    return {
      status: 'picked',
      base64: normalized.base64,
      mimeType: normalized.mimeType,
    };
  } catch (error) {
    if (isCancelFailure(error)) {
      return { status: 'cancelled' };
    }
    if (isUnsupportedFailure(error)) {
      return { status: 'unsupported' };
    }
    if (isPermissionFailure(error)) {
      return { status: source === 'camera' ? 'camera-denied' : 'photos-denied' };
    }
    return { status: 'failed' };
  }
}

const bridge: IndangTossBridge = Object.freeze({
  version: 2,
  attachBanner,
  updateBannerInset,
  detachBanner,
  saveImage,
  shareMessage,
  copyText,
  readText,
  supportsImagePick: imagePickSupported,
  pickImage,
});

try {
  window.IndangTossBridge = bridge;
  window.addEventListener('pagehide', () => {
    removeBannerDom();
  });
} catch {
  // window가 없는 환경(테스트 번들 등)에서는 아무것도 하지 않는다.
}
