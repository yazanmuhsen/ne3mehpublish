The app's fonts (SIL Open Font License), copied from github.com/google/fonts.
The app itself downloads them at run time (google_fonts). Tests cannot use the
network, so they load these files; without them every text would be measured
in the square test font and the layout checks would be meaningless.
