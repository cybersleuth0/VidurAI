/// Single place for user-facing text (EN only for now; HI/MR come with the language switch).
class AppStrings {
  static const appName = 'VidurAI';
  static const tagline = 'Honest advice before you buy.';
  static const startupError =
      "Couldn't start the app. Check your internet and try again.";
  static const retry = 'Retry';
}

/// Home / add / report text (EN only for now).
class S {
  static const bubble = 'Shop with VidurAI bubble';
  static const bubbleAllow =
      'Allow "display over other apps" for VidurAI, then tap again.';
  static const bubbleOn =
      'Bubble is on. Open a product in your shopping app and tap it.';
  static const readerTitle = 'Read full product pages';
  static const readerBody =
      'Turn on VidurAI Reader so the bubble reads the whole Blinkit page in one tap.';
  static const readerSteps =
      '1. Tap Open settings\n2. Installed apps → VidurAI Reader\n3. Turn it On → Allow\n4. Come back and tap the bubble button again';
  static const readerGrey =
      'Toggle greyed out? Tap "Toggle greyed out?", then ⋮ (top right) → Allow restricted settings, and try again.';
  static const readerOpen = 'Open settings';
  static const readerAppInfo = 'Toggle greyed out?';
  static const readerSkip = 'Skip';
  static const h1 = 'The Intelligent Way To Verify Every';
  static const heroPhrases = [
    'Electronics Purchase',
    'Skincare Formula',
    'Household Cleaner',
    'Health Device',
    'Packaged Food',
  ];
  static const sub =
      "Add a photo or screenshot. We show what's missing, what conflicts, and what it really means.";
  static const checkOne = 'Check product';
  static const tSpecs = 'Specs';
  static const tSources = 'Sources';
  static const tSafety = 'Safety';
  static const how = 'How it works';
  static const how1 = 'Add photos or screenshots';
  static const how2 = 'We find missing and wrong details';
  static const how3 = 'Get a clear verdict and best pick';
  static const trySample = 'Try a sample';
  static const trust = "We check what sellers declare. No lab tests.";
  static const addTitle = 'Add a photo of the product';
  static const takePhoto = 'Take photo';
  static const gallery = 'Choose from gallery';
  static const tip = 'Tip: keep the label in focus and fill the frame.';
  static const multiTip =
      'Tip: add front, back and side photos of the pack for a full check.';
  static const addSide = 'Add side';
  static const run = 'Run check';
  static const pipelineTitle = 'Verification pipeline';
  static const steps = <(String, String)>[
    ('Image reader', 'On-device text check'),
    ('Fact extractor', 'Gemini reads the label'),
    ('Rules check', 'Legal Metrology 2011 · FSSAI 2020'),
    ('Source cross-check', 'Listing vs pack · price · quantity'),
    ('Trust scorer', 'Rule-weighted score'),
  ];
  static const running = 'Running';
  // [step] is the 0-based current step; step == total means all done.
  static String pipelineCount(int step, int total) =>
      step >= total ? '$total/$total Done' : '${step + 1}/$total';
  static const webTitle = '🔎 What the web says';
  static const webSources = 'Sources (tap to copy link)';
  static const googleSearch = 'Google Search';
  static const linkCopied = 'Link copied';
  static const linkUnreadable =
      "Couldn't read this page. Share 2 screenshots of the product instead.";
  static const noLabelText =
      "We couldn't read the label. Turn the pack to the side with ingredients, MRP and dates, move closer and use good light.";
  static const errTimeout =
      'This is taking too long. Check your internet and try again.';
  static const errOffline = 'No internet connection. Connect and try again.';
  static const errNotSetUp =
      "This device isn't set up yet. Please contact the team.";
  static const errQuota =
      'Too many checks right now. Please wait a minute and try again.';
  static const errUnclear =
      "We couldn't read this label clearly. Try a sharper photo.";
  static const errGeneric = 'Something went wrong. Please try again.';
  static const errScreen = 'Something went wrong on this screen.';
  static const maxShared = 'Only the first 3 screenshots are used.';
  static const errorTitle = "Couldn't check this product";
  static const ok = 'Good to buy';
  static const careful = 'Think twice';
  static const problem = "Don't buy yet";
  static const proven = 'Proven';
  static const conflict = 'Conflict';
  static const missing = 'Missing';
  static const inconsistent = 'Inconsistent';
  static const unproven = 'Unproven';
  static const contradicted = 'Contradicted';
  static const listen = 'Listen';
  static const top3 = 'Top things to know';
  static const problems = 'Problems';
  static const claims = 'Claims';
  static const facts = 'Key facts';
  static const safety = 'Safety';
  static const notGiven = 'Not given';
  static const noProblems = 'No problems found in what is printed.';
  static const report = 'Report';
  static const outOf = '/ 100';
  static const foot =
      "Based only on information the sellers provided. We don't test products in a lab.";
}

/// Bubble guided-check text.
class G {
  static const askBack =
      'Swipe the product photos to the back of the pack, then tap V.';
  static const askName = 'Scroll to the product title, then tap V.';
  static const need = 'Still need: ';
  static String askOpen(String s) =>
      "In 'View details', tap '$s' to open it, then tap V.";
  static const mName = 'Product name';
  static const askSpecs =
      "Open 'View details', expand every section, then tap V.";
  static const askZoom =
      'Text is too small — zoom into the label photo (pinch) and tap V.';
  static const mAddress = "Maker's address";
  static const mIngredients = 'Ingredients';
  static const mFssai = 'FSSAI number';
  static const mDate = 'Best-before date';
  static const mQty = 'Net quantity';
  static const mMrp = 'MRP';
  static const mMaker = 'Manufacturer';
  static const mBis = 'BIS mark';
  static const mSpecs = 'Capacity / specs';
  static const mOrigin = 'Country of origin';
}
