# FlowAI

A menu bar app for macOS with two features:

- **Voice typing:** speak, and the text is typed where your cursor is.
- **Voice chat:** talk to Claude and hear the reply.

FlowAI is in early development. There is no ready-made download, so you build it on your own Mac.

## What you need

- macOS 15 or later, on an Apple silicon Mac (Intel Macs are untested)
- [Xcode](https://apps.apple.com/app/xcode/id497799835), free from the App Store (built and tested with Xcode 27.3)
- An internet connection for the first build and the speech model
- For voice chat only: an [Anthropic API key](https://platform.claude.com) (usage is billed by Anthropic)

You do not need a paid Apple Developer account.

## Install

Open Xcode once so it can finish its setup. Then run these in Terminal.

**1. Point the command line tools at Xcode**

```bash
sudo xcode-select -s /Applications/Xcode.app
```

**2. Download the code**

```bash
git clone https://github.com/kaziabidoff-gif/FlowAI.git
cd FlowAI
```

**3. Build and copy to Applications**

```bash
xcodebuild -project FlowAI.xcodeproj -scheme FlowAI -configuration Release \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=NO build

ditto build/Build/Products/Release/FlowAI.app /Applications/FlowAI.app
```

This signs the app for your Mac only. Wait for `BUILD SUCCEEDED` before the second command.

**4. Download the speech model (148 MB)**

```bash
mkdir -p ~/Library/Application\ Support/FlowAI/Models
curl -L -o ~/Library/Application\ Support/FlowAI/Models/ggml-base.bin \
  https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin
```

**5. Start FlowAI**

```bash
open /Applications/FlowAI.app
```

FlowAI has no Dock icon. Look for the microphone icon in the menu bar.

## First use

1. Click into any text field.
2. Press **Control + Shift + Space** and allow microphone access.
3. Speak, then press the same keys again to stop.
4. When asked, turn on FlowAI in **System Settings → Privacy & Security → Accessibility**. This lets it type into other apps. Without it, your text is only copied to the clipboard.

The very first transcription can take about 20 seconds. Later ones are much faster.

For voice chat, choose **Open Chat** from the menu bar icon and enter your API key. It is stored in your Mac's Keychain.

## Voice shortcuts

Choose **Edit Voice Shortcuts…** from the menu bar icon and add one code per line:

```
code 4 = Our office is at 12 Example Road.
code 1 = Best regards,\nYour Name
```

Say "code 4" while dictating and your text is typed instead. `\n` adds a new line. Do not store passwords here: the file is plain text.

## Privacy

- Speech is transcribed on your Mac. Audio is not saved.
- Voice chat sends your messages, as text, to Anthropic.
- Chat history and shortcuts are stored unencrypted in `~/Library/Application Support/FlowAI`.

## Update

Quit FlowAI, run `git pull` in the `FlowAI` folder, then repeat step 3.

After an update, macOS may stop recognising the app for Accessibility. If text is only copied, remove FlowAI from the Accessibility list and add it again.

## Uninstall

Quit FlowAI, then delete `/Applications/FlowAI.app` and `~/Library/Application Support/FlowAI`. If you entered an API key, delete the `com.kaziabid.FlowAI` item in Keychain Access.
