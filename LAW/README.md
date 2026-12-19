# LAW: where every VidurAI rule comes from

Every flag VidurAI shows cites a clause of Indian law. This folder holds the official government texts and maps each rule in [`assets/rules.json`](../assets/rules.json) to the exact clause, with the wording you can find with Ctrl+F in the PDF.

**Short answer for judges:** "Our rules come from the Legal Metrology (Packaged Commodities) Rules 2011 and the FSSAI Labelling & Display Regulations 2020, both downloaded from the government. Every rule in our app is one line in a JSON file with its clause number. The official PDFs are in our repo's LAW folder."

## Documents in this folder

| File | Law | Issued by | Version |
|---|---|---|---|
| [legal_metrology_pc_rules_2011.pdf](legal_metrology_pc_rules_2011.pdf) | Legal Metrology (Packaged Commodities) Rules, 2011 | Dept. of Consumer Affairs, Govt. of India | As amended up to 13 Feb 2026 |
| [fssai_labelling_display_2020.pdf](fssai_labelling_display_2020.pdf) | Food Safety and Standards (Labelling and Display) Regulations, 2020 | FSSAI | Compendium Version IX |
| [fssai_advertising_claims_2018.pdf](fssai_advertising_claims_2018.pdf) | Food Safety and Standards (Advertising and Claims) Regulations, 2018 | FSSAI ([source](https://fssai.gov.in/upload/uploadfiles/files/Compendium_Advertising_Claims_Regulations_16_11_2021.pdf)) | Compendium Version II, 16 Nov 2021 |

Referenced by link only (official pages):
- BIS Compulsory Registration Scheme (electronics): https://www.bis.gov.in/product-certification/products-under-compulsory-certification/scheme-ii-registration-scheme
- Drugs and Cosmetics Rules, 1945 (CDSCO): https://cdsco.gov.in/opencms/en/Acts-and-rules/Drugs-Rules/
- Consumer Protection Act, 2019: https://www.indiacode.nic.in (search "Consumer Protection Act, 2019")

## Label rules (what must be printed on the pack)

LM = Legal Metrology (Packaged Commodities) Rules 2011. FSSAI = FSS (Labelling & Display) Regulations 2020. LM applies to cosmetics, electronics, household and healthcare; FSSAI applies to food (LM Rule 6(1)(a) Explanation III sends food labelling to FSSAI).

| # | VidurAI check | Category | Citation | Wording in the official text |
|---|---|---|---|---|
| 1 | Product type stated | non-food | LM Rule 6(1)(b) | "The common or generic names of the commodity contained in the package…" |
| 2 | Name of food stated | food | FSSAI Reg 5(1) | "Every package of food shall carry name of the food which indicate the true nature of the food…" |
| 3 | Maker's name and address | non-food | LM Rule 6(1)(a) | "the name and address of the manufacturer, or where the manufacturer is not the packer, the name and address of the manufacturer and packer…" |
| 4 | Maker's name and address | food | FSSAI Reg 5(6) | "The name and complete address of the brand owner… shall be declared on the label." |
| 5 | Importer named (imported goods) | non-food | LM Rule 6(1)(a) | "…for any imported package the name and address of the importer shall be mentioned" |
| 6 | Importer named (imported goods) | food | FSSAI Reg 5(7)(c) (also 5(6)(b)) | "In case of imported food products, the importer shall display FSSAI logo and license number along with name and address of importer." |
| 7 | Country of origin (imported goods) | non-food | LM Rule 6(1)(aa) | "The name of the country of origin or manufacture or assembly in case of imported products shall be mentioned on the package" |
| 8 | Country of origin (imported goods) | food | FSSAI Reg 5(12) | "The country of origin of the food shall be declared on the label of food imported into India." |
| 9 | Net quantity | all | LM Rule 6(1)(c) | "The net quantity, in terms of the standard unit of weight or measure…" |
| 10 | Month/year of manufacture | electronics, household, healthcare | LM Rule 6(1)(d) | "The month and year in which the commodity is manufactured shall be mentioned in the package" |
| 11 | Month/year of manufacture | cosmetic | LM Rule 6(1)(d), proviso | "Provided also that for packages containing cosmetics products, the provisions of the Drugs and Cosmetics Rules, 1945 shall apply." |
| 12 | Date of manufacture | food | FSSAI Reg 5(10) | "'Date of manufacture or packaging' and 'Expiry/Use by' shall be declared on the label." |
| 13 | Best before / expiry | food | FSSAI Reg 5(10) | same as above |
| 14 | MRP incl. taxes | all | LM Rule 6(1)(e) | "the retail sale price of the package shall clearly indicate that it is the maximum retail price inclusive of all taxes in Indian currency" |
| 15 | Unit sale price (₹ per g/ml) | all | LM Rule 6(11) | "The unit sale price in rupees, rounded off to the nearest two decimal place, shall be declared on every pre-packaged commodities…" (in force from 1 Jan 2024) |
| 16 | Consumer care contact | all | LM Rule 6(2) | "Every package shall bear the name, address, telephone number, e-mail address of the person who can be or the office which can be contacted, in case of consumer complaints" |
| 17 | Batch number | food | FSSAI Reg 5(9) | "A batch number or code number or lot number shall be declared on the label." |
| 18 | FSSAI licence (14 digits) | food | FSSAI Reg 5(7) | "The FSSAI logo and license number under the Act shall be displayed on the label… Lic. No. XXXXXXXXXXXXXX" (14 digits) |
| 19 | Ingredients list | food | FSSAI Reg 5(2) | "Except for single ingredient foods, a list of ingredients shall be declared on the label…" |
| 20 | Nutrition information | food | FSSAI Reg 5(3) | "Nutritional information…" (energy, protein, carbohydrate, sugars, fat per 100 g/ml) |
| 21 | BIS / ISI registration mark (**safety item**) | electronics | Electronics and IT Goods (Requirements for Compulsory Registration) Order 2021, under the BIS Act 2016 | Notified electronics (power banks, chargers, etc.) must carry the BIS Standard Mark with registration number R-XXXXXXXX. See BIS link above. |

The other 3 entries in `rules.json` (selling price, battery mAh, rated Wh) are **fact rows, not legal checks**. They are shown in Key facts and used for conflicts and unit price, and they never cost points as "missing". So: **24 entries = 21 legal checks + 3 fact rows.**

## Claim rules (FSS Advertising & Claims Regulations 2018)

| Claim on pack | VidurAI test | Citation | Wording in the official text |
|---|---|---|---|
| "No added sugar" | Contradicted if any sugar word (sugar, jaggery, honey, glucose, syrup, dextrose, fructose, maltose, molasses) is in the ingredients | Reg 6(1) Non-addition of sugars | "Claims regarding the non-addition of sugars… may be made if… no sugars of any type have been added to the food (Examples: sucrose, glucose, honey, molasses, corn syrup, etc.)" |
| "Sugar free" | Contradicted if sugar is in the ingredients or sugars > 0.5 g/100 g | Schedule I, item 10 | "Free: The product contains not more than 0.5 g of sugars per 100 g for solids or 100 ml for liquids." |
| "High fibre" | Needs ≥ 6 g fibre per 100 g | Schedule I, item 14 | "High Or Rich: The product contains at least 6 g of fibre per 100 g…" |
| "High protein" | Needs ≥ 10 g protein per 100 g | Schedule I, item 11 | "Rich / High: 20% of RDA per 100 g for solids". **Note:** the law states 20% of the RDA. We use 10 g as an approximation (20% of the ~54 g/day adult protein RDA ≈ 10.8 g). Say this honestly if asked. |
| "Made with whole oats" | Proven if oats are in the ingredients | no specific clause (fact check only) | none |

Misleading claims in general: **Consumer Protection Act 2019, Section 2(28)** defines "misleading advertisement".

## Scoring

The points (−10 missing, −15 conflict, −10 maths, −15 contradicted claim, −5 unproven claim) are **our own weights**, not from any law. Only the rules themselves come from law. Say so if asked.
