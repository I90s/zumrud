ZFFmpeg.framework inside Zumrud Live is built from unmodified sources:
  FFmpeg 7.1.5  https://github.com/FFmpeg/FFmpeg/tree/n7.1.5   (LGPL 2.1 or later, see LGPL-2.1.txt)
  dav1d 1.5.5   https://github.com/videolan/dav1d/tree/1.5.5   (BSD 2-Clause, see dav1d.txt)

To rebuild it on a Mac with Xcode, meson, ninja and pkgconf, put the scripts in a folder named "scripts" and run:
  bash scripts/build-ffmpeg.sh
  bash scripts/make-xcframework.sh
Then replace ZFFmpeg.framework in the app's Frameworks folder with your build and sign the app again.
