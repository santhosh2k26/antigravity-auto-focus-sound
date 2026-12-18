#include "uia_focus_helper.h"

#include <UIAutomation.h>
#include <Windows.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <mmsystem.h>

#include <algorithm>
#include <atomic>
#include <cmath>
#include <condition_variable>
#include <cstdint>
#include <cwctype>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace {

// ---------------------------------------------------------------------------
// Low-latency polyphonic waveOut mechanical-pop keystroke sound engine
// ---------------------------------------------------------------------------

constexpr int kAudioVoices = 12;
constexpr uint32_t kSampleRate = 44100;
constexpr uint32_t kNumSamples = static_cast<uint32_t>(kSampleRate * 0.024);  // 24 ms

std::mutex g_audio_mutex;
std::condition_variable g_audio_cv;
std::vector<int16_t> g_pcm_buffer;
std::atomic<uint32_t> g_pending_clicks{0};
bool g_audio_shutdown = false;
std::atomic<bool> g_audio_thread_started{false};
std::atomic<bool> g_typing_sound_enabled{false};
double g_typing_volume = 0.85;

HWAVEOUT g_wave_out = nullptr;
WAVEHDR g_wave_headers[kAudioVoices]{};
std::vector<int16_t> g_voice_buffers[kAudioVoices];
int g_next_voice = 0;

std::vector<int16_t> BuildKeystrokePcm(double volume) {
  std::vector<int16_t> pcm(kNumSamples);
  const double vol = std::clamp(volume, 0.0, 1.0);
  const double two_pi = 6.283185307179586;
  double phase = 0.0;

  for (uint32_t i = 0; i < kNumSamples; ++i) {
    const double t = static_cast<double>(i) / kSampleRate;
    const double progress = static_cast<double>(i) / kNumSamples;

    // Soft attack, punchy cute pop decay, louder and crystal clear
    const double attack = (progress < 0.05)
        ? 0.5 * (1.0 - std::cos(3.14159265 * progress / 0.05))
        : 1.0;
    const double decay = std::exp(-t * 175.0);
    const double env = attack * decay;

    // Crisp cute pop pitch glide (760 Hz -> 340 Hz)
    const double freq = 340.0 + 420.0 * std::exp(-t * 190.0);
    phase += two_pi * freq / kSampleRate;

    const double pop = std::sin(phase);
    const double warmth = 0.40 * std::sin(phase * 0.5);
    const double crisp = 0.20 * std::sin(phase * 2.0) * std::exp(-t * 340.0);

    double sample = (pop + warmth + crisp) * env * vol * 0.95;
    sample = std::tanh(sample);  // Smooth soft-clip for high loudness without harshness
    pcm[i] = static_cast<int16_t>(std::clamp(sample, -1.0, 1.0) * 32767.0);
  }
  return pcm;
}

void PlayOneVoiceLocked(const std::vector<int16_t>& pcm) {
  if (!g_wave_out) {
    WAVEFORMATEX wfx{};
    wfx.wFormatTag = WAVE_FORMAT_PCM;
    wfx.nChannels = 1;
    wfx.nSamplesPerSec = kSampleRate;
    wfx.wBitsPerSample = 16;
    wfx.nBlockAlign = 2;
    wfx.nAvgBytesPerSec = kSampleRate * 2;
    if (waveOutOpen(&g_wave_out, WAVE_MAPPER, &wfx, 0, 0, CALLBACK_NULL) !=
        MMSYSERR_NOERROR) {
      g_wave_out = nullptr;
      return;
    }
  }

  int slot = -1;
  for (int offset = 0; offset < kAudioVoices; ++offset) {
    const int candidate = (g_next_voice + offset) % kAudioVoices;
    const DWORD flags = g_wave_headers[candidate].dwFlags;
    if ((flags & WHDR_PREPARED) == 0 || (flags & WHDR_DONE) != 0) {
      slot = candidate;
      break;
    }
  }
  if (slot < 0) return;
  g_next_voice = (slot + 1) % kAudioVoices;

  WAVEHDR& hdr = g_wave_headers[slot];
  if (hdr.dwFlags & WHDR_PREPARED) {
    if (waveOutUnprepareHeader(g_wave_out, &hdr, sizeof(WAVEHDR)) !=
        MMSYSERR_NOERROR) {
      return;
    }
  }

  g_voice_buffers[slot] = pcm;
  ZeroMemory(&hdr, sizeof(WAVEHDR));
  hdr.lpData = reinterpret_cast<LPSTR>(g_voice_buffers[slot].data());
  hdr.dwBufferLength = static_cast<DWORD>(g_voice_buffers[slot].size() * sizeof(int16_t));

  if (waveOutPrepareHeader(g_wave_out, &hdr, sizeof(WAVEHDR)) == MMSYSERR_NOERROR) {
    if (waveOutWrite(g_wave_out, &hdr, sizeof(WAVEHDR)) != MMSYSERR_NOERROR) {
      waveOutUnprepareHeader(g_wave_out, &hdr, sizeof(WAVEHDR));
    }
  }
}

void EnsureAudioThreadStarted() {
  bool expected = false;
  if (!g_audio_thread_started.compare_exchange_strong(expected, true)) return;
  try {
    {
      std::lock_guard<std::mutex> lock(g_audio_mutex);
      if (g_pcm_buffer.empty()) {
        g_pcm_buffer = BuildKeystrokePcm(g_typing_volume);
      }
    }
    std::thread([]() {
      while (true) {
        uint32_t count = 0;
        std::vector<int16_t> local_pcm;
        {
          std::unique_lock<std::mutex> lock(g_audio_mutex);
          g_audio_cv.wait(lock, []() {
            return g_pending_clicks.load() > 0 || g_audio_shutdown;
          });
          if (g_audio_shutdown) break;
          count = g_pending_clicks.exchange(0);
          local_pcm = g_pcm_buffer;
        }
        if (!local_pcm.empty()) {
          // Play up to kAudioVoices queued strokes without dropping fast typing.
          const uint32_t to_play = std::min<uint32_t>(count, kAudioVoices);
          for (uint32_t i = 0; i < to_play; ++i) {
            PlayOneVoiceLocked(local_pcm);
          }
        }
      }
    }).detach();
  } catch (...) {
    g_audio_thread_started.store(false);
  }
}

void TriggerTypingSoundAsync() {
  EnsureAudioThreadStarted();
  g_pending_clicks.fetch_add(1);
  g_audio_cv.notify_one();
}

void UpdateTypingSoundConfig(bool enabled, double volume) {
  g_typing_sound_enabled.store(enabled);
  {
    std::lock_guard<std::mutex> lock(g_audio_mutex);
    g_typing_volume = std::clamp(volume, 0.0, 1.0);
    g_pcm_buffer = BuildKeystrokePcm(g_typing_volume);
  }
  if (enabled) {
    EnsureAudioThreadStarted();
  }
}

// ---------------------------------------------------------------------------
// Low-level keyboard & mouse hooks (non-blocking, CallNextHookEx immediately)
// ---------------------------------------------------------------------------

HHOOK g_keyboard_hook = nullptr;
HHOOK g_mouse_hook = nullptr;
std::atomic<bool> g_center_click_enabled{false};
std::atomic<bool> g_center_click_pending{false};
std::atomic<uintptr_t> g_center_click_hwnd{0};
POINT g_mouse_down_pt{0, 0};
bool g_mouse_down_valid = false;

bool IsPureModifierVk(DWORD vk) {
  switch (vk) {
    case VK_SHIFT:
    case VK_LSHIFT:
    case VK_RSHIFT:
    case VK_CONTROL:
    case VK_LCONTROL:
    case VK_RCONTROL:
    case VK_MENU:
    case VK_LMENU:
    case VK_RMENU:
    case VK_LWIN:
    case VK_RWIN:
    case VK_CAPITAL:
      return true;
    default:
      return false;
  }
}

bool IsAntigravityWindow(HWND hwnd);
void EnsureFocusTrackerStarted();

HWND g_cached_fg_hwnd = nullptr;
bool g_cached_fg_is_antigravity = false;
std::atomic<bool> g_editor_sound_allowed{false};
std::thread g_focus_tracker_thread;
std::atomic<bool> g_focus_tracker_started{false};

bool IsForegroundAntigravityCached() {
  HWND fg = GetForegroundWindow();
  if (fg != g_cached_fg_hwnd) {
    g_cached_fg_hwnd = fg;
    g_cached_fg_is_antigravity = IsAntigravityWindow(fg);
    if (!g_cached_fg_is_antigravity) {
      g_editor_sound_allowed.store(false);
    }
  }
  return g_cached_fg_is_antigravity;
}

LRESULT CALLBACK KeyboardHookProc(int nCode, WPARAM wParam, LPARAM lParam) {
  if (nCode == HC_ACTION && g_typing_sound_enabled.load() &&
      (wParam == WM_KEYDOWN || wParam == WM_SYSKEYDOWN)) {
    const auto* kb = reinterpret_cast<const KBDLLHOOKSTRUCT*>(lParam);
    if (kb && (kb->flags & LLKHF_INJECTED) == 0 && !IsPureModifierVk(kb->vkCode)) {
      if (IsForegroundAntigravityCached() && g_editor_sound_allowed.load()) {
        TriggerTypingSoundAsync();
      }
    }
  }
  return CallNextHookEx(nullptr, nCode, wParam, lParam);
}

bool IsAntigravityWindow(HWND hwnd) {
  if (!hwnd) return false;
  DWORD pid = 0;
  GetWindowThreadProcessId(hwnd, &pid);
  if (pid == 0) return false;

  HANDLE proc = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
  if (!proc) return false;

  wchar_t path[1024];
  DWORD size = 1024;
  bool match = false;
  if (QueryFullProcessImageNameW(proc, 0, path, &size)) {
    std::wstring full(path, size);
    const size_t slash = full.find_last_of(L'\\');
    std::wstring name = (slash != std::wstring::npos) ? full.substr(slash + 1) : full;
    std::transform(name.begin(), name.end(), name.begin(),
                   [](wchar_t c) { return static_cast<wchar_t>(std::towlower(c)); });
    if (name == L"antigravity ide.exe" || name == L"antigravity.exe" ||
        name == L"antigravity-ide.exe") {
      match = true;
    }
  }
  CloseHandle(proc);
  return match;
}

LRESULT CALLBACK MouseHookProc(int nCode, WPARAM wParam, LPARAM lParam) {
  if (nCode == HC_ACTION && g_center_click_enabled.load()) {
    const auto* ms = reinterpret_cast<const MSLLHOOKSTRUCT*>(lParam);
    if (ms && (ms->flags & LLMHF_INJECTED) == 0) {
      if (wParam == WM_LBUTTONDOWN) {
        g_mouse_down_pt = ms->pt;
        g_mouse_down_valid = true;
      } else if (wParam == WM_LBUTTONUP && g_mouse_down_valid) {
        g_mouse_down_valid = false;
        const long dx = std::abs(ms->pt.x - g_mouse_down_pt.x);
        const long dy = std::abs(ms->pt.y - g_mouse_down_pt.y);
        // Only treat as a click (not a drag/selection/resize)
        if (dx <= 6 && dy <= 6) {
          HWND fg = GetForegroundWindow();
          if (IsAntigravityWindow(fg)) {
            RECT r{0, 0, 0, 0};
            if (GetWindowRect(fg, &r)) {
              const long w = r.right - r.left;
              const long h = r.bottom - r.top;
              if (w > 400 && h > 300) {
                const long x = ms->pt.x - r.left;
                const long y = ms->pt.y - r.top;
                // Treat navigation in the workbench (Explorer, editor tabs, and
                // page content) as a focus request. Keep the chat pane and window
                // chrome out of this region so its Send controls remain clickable.
                if (x >= static_cast<long>(w * 0.03) &&
                    x <= static_cast<long>(w * 0.62) &&
                    y >= 42 &&
                    y <= static_cast<long>(h * 0.92)) {
                  g_center_click_hwnd.store(reinterpret_cast<uintptr_t>(fg));
                  g_center_click_pending.store(true);
                }
              }
            }
          }
        }
      }
    }
  }
  return CallNextHookEx(nullptr, nCode, wParam, lParam);
}

void SyncHooks() {
  if (g_typing_sound_enabled.load()) {
    EnsureFocusTrackerStarted();
    if (!g_keyboard_hook) {
      g_keyboard_hook = SetWindowsHookExW(WH_KEYBOARD_LL, KeyboardHookProc,
                                          GetModuleHandleW(nullptr), 0);
    }
  } else if (g_keyboard_hook) {
    UnhookWindowsHookEx(g_keyboard_hook);
    g_keyboard_hook = nullptr;
    g_editor_sound_allowed.store(false);
  }

  if (g_center_click_enabled.load()) {
    if (!g_mouse_hook) {
      g_mouse_hook = SetWindowsHookExW(WH_MOUSE_LL, MouseHookProc,
                                       GetModuleHandleW(nullptr), 0);
    }
  } else if (g_mouse_hook) {
    UnhookWindowsHookEx(g_mouse_hook);
    g_mouse_hook = nullptr;
  }
}

// ---------------------------------------------------------------------------
// UI Automation chat inspection & direct SetFocus
// ---------------------------------------------------------------------------

std::wstring ToLower(std::wstring s) {
  std::transform(s.begin(), s.end(), s.begin(),
                 [](wchar_t c) { return static_cast<wchar_t>(std::towlower(c)); });
  return s;
}

bool ContainsInsensitive(const std::wstring& haystack,
                         const std::wstring& needle) {
  if (needle.empty()) return false;
  return ToLower(haystack).find(ToLower(needle)) != std::wstring::npos;
}

std::wstring GetBstrString(BSTR bstr) {
  if (!bstr) return L"";
  return std::wstring(bstr, SysStringLen(bstr));
}

struct ElementInfo {
  CONTROLTYPEID control_type = 0;
  std::wstring name;
  std::wstring class_name;
  std::wstring automation_id;
  BOOL is_keyboard_focusable = FALSE;
  RECT rect{0, 0, 0, 0};
};

class ScopedComInitialization {
 public:
  explicit ScopedComInitialization(DWORD model)
      : result_(CoInitializeEx(nullptr, model)) {}

  ~ScopedComInitialization() {
    if (SUCCEEDED(result_)) CoUninitialize();
  }

  bool ready() const {
    return SUCCEEDED(result_) || result_ == RPC_E_CHANGED_MODE;
  }

 private:
  HRESULT result_;
};

ElementInfo ReadElementInfo(IUIAutomationElement* elem) {
  ElementInfo info;
  if (!elem) return info;

  elem->get_CurrentControlType(&info.control_type);
  elem->get_CurrentIsKeyboardFocusable(&info.is_keyboard_focusable);
  elem->get_CurrentBoundingRectangle(&info.rect);

  BSTR bstr = nullptr;
  if (SUCCEEDED(elem->get_CurrentName(&bstr)) && bstr) {
    info.name = GetBstrString(bstr);
    SysFreeString(bstr);
  }
  bstr = nullptr;
  if (SUCCEEDED(elem->get_CurrentClassName(&bstr)) && bstr) {
    info.class_name = GetBstrString(bstr);
    SysFreeString(bstr);
  }
  bstr = nullptr;
  if (SUCCEEDED(elem->get_CurrentAutomationId(&bstr)) && bstr) {
    info.automation_id = GetBstrString(bstr);
    SysFreeString(bstr);
  }
  return info;
}

bool IsTerminalElement(const ElementInfo& info) {
  return ContainsInsensitive(info.class_name, L"xterm") ||
         ContainsInsensitive(info.name, L"terminal") ||
         ContainsInsensitive(info.name, L"powershell") ||
         ContainsInsensitive(info.name, L"cmd.exe") ||
         ContainsInsensitive(info.automation_id, L"terminal");
}

bool IsTerminalOrEditorElement(const ElementInfo& info) {
  if (IsTerminalElement(info)) return true;
  if (ContainsInsensitive(info.class_name, L"inputarea") ||
      ContainsInsensitive(info.class_name, L"monaco") ||
      ContainsInsensitive(info.name, L"editor")) {
    return true;
  }
  return false;
}

bool IsInRightChatRegion(const ElementInfo& info, const RECT& win_rect) {
  const long win_width = win_rect.right - win_rect.left;
  const long win_height = win_rect.bottom - win_rect.top;
  if (win_width <= 0 || win_height <= 0) return false;

  const long elem_width = info.rect.right - info.rect.left;
  const long elem_height = info.rect.bottom - info.rect.top;
  if (elem_width <= 40 || elem_height <= 12) return false;

  const long right_threshold = win_rect.left + static_cast<long>(win_width * 0.55);
  const long top_threshold = win_rect.top + static_cast<long>(win_height * 0.45);
  return info.rect.left >= right_threshold && info.rect.top >= top_threshold;
}

bool IsChatInputElement(const ElementInfo& info, const RECT& win_rect) {
  if (IsTerminalOrEditorElement(info)) return false;

  const bool is_text_type =
      info.control_type == UIA_EditControlTypeId ||
      info.control_type == UIA_DocumentControlTypeId;
  if (!is_text_type) return false;

  if (ContainsInsensitive(info.name, L"ask anything") ||
      ContainsInsensitive(info.name, L"chat") ||
      ContainsInsensitive(info.name, L"message") ||
      ContainsInsensitive(info.name, L"prompt") ||
      ContainsInsensitive(info.automation_id, L"chat")) {
    return true;
  }

  if (info.is_keyboard_focusable && IsInRightChatRegion(info, win_rect)) {
    return true;
  }

  return false;
}

bool IsEditorAreaElement(const ElementInfo& info, const RECT& win_rect) {
  // Never play typing sound in Antigravity Chat.
  if (IsChatInputElement(info, win_rect)) {
    return false;
  }
  // Play typing sound in Antigravity Editor or Antigravity Terminal.
  if (IsTerminalElement(info)) {
    return true;
  }
  if (ContainsInsensitive(info.class_name, L"inputarea") ||
      ContainsInsensitive(info.class_name, L"monaco") ||
      ContainsInsensitive(info.name, L"editor")) {
    return true;
  }
  const bool is_text_type =
      info.control_type == UIA_EditControlTypeId ||
      info.control_type == UIA_DocumentControlTypeId;
  if (!is_text_type) return false;

  const long win_width = win_rect.right - win_rect.left;
  if (win_width <= 0) return false;
  const long center_left = win_rect.left + static_cast<long>(win_width * 0.20);
  const long center_right = win_rect.left + static_cast<long>(win_width * 0.65);
  return info.rect.left >= center_left && info.rect.left <= center_right;
}

void EnsureFocusTrackerStarted() {
  if (g_focus_tracker_started.exchange(true)) return;
  g_focus_tracker_thread = std::thread([]() {
    CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    IUIAutomation* uia = nullptr;
    CoCreateInstance(CLSID_CUIAutomation, nullptr, CLSCTX_INPROC_SERVER,
                     IID_IUIAutomation, reinterpret_cast<void**>(&uia));

    while (true) {
      Sleep(220);
      if (!g_typing_sound_enabled.load() || !uia) {
        g_editor_sound_allowed.store(false);
        continue;
      }

      HWND fg = GetForegroundWindow();
      if (!IsAntigravityWindow(fg)) {
        g_editor_sound_allowed.store(false);
        continue;
      }

      RECT win_rect{0, 0, 0, 0};
      GetWindowRect(fg, &win_rect);

      IUIAutomationElement* focused = nullptr;
      if (SUCCEEDED(uia->GetFocusedElement(&focused)) && focused) {
        ElementInfo info = ReadElementInfo(focused);
        g_editor_sound_allowed.store(IsEditorAreaElement(info, win_rect));
        focused->Release();
      }
    }
  });
  g_focus_tracker_thread.detach();
}

flutter::EncodableMap InspectAndFocusChat(HWND target_hwnd) {
  bool already_focused = false;
  bool focused_via_uia = false;
  bool is_terminal_or_editor = false;

  RECT win_rect{0, 0, 0, 0};
  if (target_hwnd != nullptr) {
    GetWindowRect(target_hwnd, &win_rect);
  }

  ScopedComInitialization com_initialization(COINIT_APARTMENTTHREADED);
  if (!com_initialization.ready()) {
    return flutter::EncodableMap{
        {flutter::EncodableValue("alreadyFocused"), flutter::EncodableValue(false)},
        {flutter::EncodableValue("focusedViaUia"), flutter::EncodableValue(false)},
        {flutter::EncodableValue("isTerminalOrEditor"), flutter::EncodableValue(false)},
    };
  }

  IUIAutomation* uia = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_CUIAutomation, nullptr, CLSCTX_INPROC_SERVER,
                                IID_IUIAutomation, reinterpret_cast<void**>(&uia));
  if (FAILED(hr) || !uia) {
    return flutter::EncodableMap{
        {flutter::EncodableValue("alreadyFocused"), flutter::EncodableValue(false)},
        {flutter::EncodableValue("focusedViaUia"), flutter::EncodableValue(false)},
        {flutter::EncodableValue("isTerminalOrEditor"), flutter::EncodableValue(false)},
    };
  }

  IUIAutomationElement* focused = nullptr;
  if (SUCCEEDED(uia->GetFocusedElement(&focused)) && focused) {
    ElementInfo focused_info = ReadElementInfo(focused);
    if (IsChatInputElement(focused_info, win_rect)) {
      already_focused = true;
    } else if (IsTerminalOrEditorElement(focused_info)) {
      is_terminal_or_editor = true;
    }
    focused->Release();
  }

  if (!already_focused && target_hwnd != nullptr) {
    IUIAutomationElement* root = nullptr;
    if (SUCCEEDED(uia->ElementFromHandle(target_hwnd, &root)) && root) {
      IUIAutomationCondition* edit_cond = nullptr;
      IUIAutomationCondition* doc_cond = nullptr;
      IUIAutomationCondition* or_cond = nullptr;

      VARIANT v_edit;
      v_edit.vt = VT_I4;
      v_edit.lVal = UIA_EditControlTypeId;
      uia->CreatePropertyCondition(UIA_ControlTypePropertyId, v_edit, &edit_cond);

      VARIANT v_doc;
      v_doc.vt = VT_I4;
      v_doc.lVal = UIA_DocumentControlTypeId;
      uia->CreatePropertyCondition(UIA_ControlTypePropertyId, v_doc, &doc_cond);

      if (edit_cond && doc_cond) {
        uia->CreateOrCondition(edit_cond, doc_cond, &or_cond);
      }

      if (or_cond) {
        IUIAutomationElementArray* matches = nullptr;
        if (SUCCEEDED(root->FindAll(TreeScope_Descendants, or_cond, &matches)) &&
            matches) {
          int count = 0;
          matches->get_Length(&count);
          const int limit = (count < 60) ? count : 60;
          for (int i = 0; i < limit; ++i) {
            IUIAutomationElement* candidate = nullptr;
            if (SUCCEEDED(matches->GetElement(i, &candidate)) && candidate) {
              ElementInfo info = ReadElementInfo(candidate);
              if (IsChatInputElement(info, win_rect)) {
                if (SUCCEEDED(candidate->SetFocus())) {
                  focused_via_uia = true;
                  candidate->Release();
                  break;
                }
              }
              candidate->Release();
            }
          }
          matches->Release();
        }
      }

      if (or_cond) or_cond->Release();
      if (edit_cond) edit_cond->Release();
      if (doc_cond) doc_cond->Release();
      root->Release();
    }
  }

  uia->Release();

  return flutter::EncodableMap{
      {flutter::EncodableValue("alreadyFocused"),
       flutter::EncodableValue(already_focused)},
      {flutter::EncodableValue("focusedViaUia"),
       flutter::EncodableValue(focused_via_uia)},
      {flutter::EncodableValue("isTerminalOrEditor"),
       flutter::EncodableValue(is_terminal_or_editor)},
  };
}

}  // namespace

void RegisterUiaFocusChannel(flutter::FlutterEngine* engine) {
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          engine->messenger(), "com.antigravity.autofocus/windows_uia",
          &flutter::StandardMethodCodec::GetInstance());

  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "inspectAndFocusChat") {
          HWND target_hwnd = GetForegroundWindow();
          if (const auto* args =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto it = args->find(flutter::EncodableValue("hwnd"));
            if (it != args->end()) {
              if (const auto* val = std::get_if<int64_t>(&it->second)) {
                target_hwnd = reinterpret_cast<HWND>(static_cast<uintptr_t>(*val));
              } else if (const auto* val32 = std::get_if<int32_t>(&it->second)) {
                target_hwnd = reinterpret_cast<HWND>(static_cast<uintptr_t>(*val32));
              }
            }
          }
          result->Success(flutter::EncodableValue(InspectAndFocusChat(target_hwnd)));
        } else if (call.method_name() == "configureNativeFeatures") {
          bool sound_enabled = false;
          double sound_volume = 0.7;
          bool center_click = false;
          if (const auto* args =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto s_it = args->find(flutter::EncodableValue("typingSoundEnabled"));
            if (s_it != args->end()) {
              if (const auto* b = std::get_if<bool>(&s_it->second)) {
                sound_enabled = *b;
              }
            }
            auto v_it = args->find(flutter::EncodableValue("typingSoundVolume"));
            if (v_it != args->end()) {
              if (const auto* d = std::get_if<double>(&v_it->second)) {
                sound_volume = *d;
              }
            }
            auto c_it = args->find(flutter::EncodableValue("focusOnCenterClick"));
            if (c_it != args->end()) {
              if (const auto* b = std::get_if<bool>(&c_it->second)) {
                center_click = *b;
              }
            }
          }
          g_center_click_enabled.store(center_click);
          UpdateTypingSoundConfig(sound_enabled, sound_volume);
          SyncHooks();
          result->Success();
        } else if (call.method_name() == "consumeCenterClick") {
          const bool pending = g_center_click_pending.exchange(false);
          const int64_t hwnd_val =
              pending ? static_cast<int64_t>(g_center_click_hwnd.load()) : 0;
          result->Success(flutter::EncodableValue(hwnd_val));
        } else if (call.method_name() == "playTestTypingSound") {
          TriggerTypingSoundAsync();
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  channel.release();
}
