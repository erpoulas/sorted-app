<p align="center"><img src="docs/logo.png" alt="Sorted" width="320"></p>

# Sorted

**Sorts your messy Mac with AI that never sends your files anywhere.**

Everyone has a Downloads folder full of `scan0021.pdf`, `essay_FINAL_v3 (1).docx` and `New Folder (2)`. Sorted is a Mac app that clears out what you don't need, then reads what's left and suggests a tidy folder and a clearer name for each file.

Most AI tools that could help want you to upload your files first. Those files can be tax forms, medical letters and private photos, so Sorted does it all on your own Mac, using Apple Intelligence. The app has no permission to use the internet, so it couldn't send your files anywhere if it tried.

![The Clean up step, with copies marked Trash and the best one marked Keep](docs/clean-up.png)

## Why I made it

I got a new laptop and had to go through all my old files. There were so many copies, and names that told me nothing, that I built an app to help me sort through them.

The privacy behind Apple Intelligence is what made me excited to build it. The AI runs right on the Mac and your data is stored privately there, so this is an AI app I could trust with my own files.

## How it works

1. **Choose a folder.** Pick one, drag one in, or try the practice folder that comes with the app.
2. **Clean up.** Sorted finds things you may not need and shows how much space you'd get back.
3. **Sort.** Apple Intelligence reads each file and suggests where it goes. You can change anything in the plan.
4. **Done.** If you change your mind, put back all of it or just a few files.

![The Sort step, with files on the left and the planned folders on the right](docs/sort.png)

## What it can do

**Clean up**
- Finds exact copies of files and whole folders, and explains which one is best to keep
- Points out folders that are almost the same, such as two versions of a project, and lists what's different
- Finds old drafts, big files, leftover Windows files and installers for apps you already have
- Shows a preview of any file, so you know what it is before you decide

**Sort**
- Suggests folders and names based on what's inside a file, not just what it's called
- Reads documents, slides, zip files, and text in pictures and scans
- Uses the folders you already have, so your bills go into your own Bills folder
- Has a student mode that sorts school files by class

## Your files stay safe

- **Nothing changes until you say so.** Sorted shows its plan first, and you approve it.
- **Nothing is deleted.** Files go to the Mac's Trash, and every move is written down so it can be undone.
- **Documents always start on Keep.** Only you can choose to trash one, even if it's an exact copy.
- **Code stays in one piece.** Sorted never renames code files or changes what is inside a code folder. Repositories, games and 3D projects stay where they are.
- **No file is ever replaced.** If a name is taken, the new file gets a number.

The AI can still get things wrong, like putting a boarding pass in the wrong folder. That's why every suggestion can be changed before anything moves.

## Tech stack

| Part | Built with |
| --- | --- |
| App | Swift and SwiftUI |
| AI | Apple's Foundation Models framework, running on the Mac |
| Reading files | Vision for text in pictures, PDFKit for PDFs |
| Previews | Quick Look |
| Finding copies | SHA-256 hashes, checked only when the sizes match |
| Privacy | macOS App Sandbox with no network permission |
| Tests | Swift Testing |

It uses no outside packages.

## Try it

You need a Mac with macOS 26 or later, and Xcode 27 or later. Sorting also needs [Apple Intelligence](https://support.apple.com/en-us/121115) turned on. Cleaning up works without it.

1. Download or clone this repo.
2. Open `Sorted.xcodeproj` in Xcode.
3. Press the Run button.
4. Click **Try it on a practice folder** to use made-up files first.

To run the tests, press Command-U in Xcode.

## How the code is organized

| Folder | What's in it |
| --- | --- |
| `Sorted/App` | The steps, and what is marked Keep or Trash |
| `Sorted/Scan` | Looking for copies, similar folders, old versions, installers and junk |
| `Sorted/Read` | Getting the text out of files |
| `Sorted/AI` | Asking Apple Intelligence about files and planning the folders |
| `Sorted/Changes` | Moving files, and undoing it |
| `Sorted/Screens` | Everything you see |
| `SampleMess` | The made-up practice files |
| `SortedTests` | The tests |
