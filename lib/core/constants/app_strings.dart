/// User-visible strings in one place.
class AppStrings {
  AppStrings._();

  static const String appName = 'Shop Scraper';
  static const String appTagline = '4-marketplace store analyzer — live data only';
  static const String shopifyOnlyNote =
      'Shopify works with no key. Etsy, Amazon and eBay need their official API key in backend/.env (Step 3).';

  static const String navHome = 'Home';
  static const String navAnalyzer = 'Analyzer';
  static const String navResearch = 'Research';
  static const String navSaved = 'Saved';
  static const String navCompetitors = 'Competitors';
  static const String navTrending = 'Trending';
  static const String navSettings = 'Settings';

  static const String analyzeHint = 'Paste a store URL (Shopify / Etsy / eBay / Amazon)';
  static const String analyzeExample = 'https://www.allbirds.com';
  static const String analyzeButton = 'Analyze store';
  static const String noFakeDataNote =
      'No demo data: if the fetch fails you will see an error, never invented products.';
}
