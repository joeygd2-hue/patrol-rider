# Physically Based material values (converted table)

Converted from `deploy/v2/materials.json` of https://github.com/AntonPalmqvist/physically-based (CC0 1.0).
Base colour converted from linear sRGB to 8-bit sRGB (what you type into Roblox `Color3.fromRGB`, or paint in an albedo map).
Roughness/metalness are the database's values (0..1). IOR = real index of refraction where given. Each row's references are in the JSON (`materials.json`, kept next to this file).

| Material | Category | Base colour sRGB (R,G,B) | Hex | Metalness | Roughness | IOR | Tags |
|---|---|---|---|---|---|---|---|
| Diamond | Crystal | 255,255,255 | #FFFFFF | 0 | 0 | 2.4168 |  |
| Glass (Borosilicate) | Crystal | 254,254,253 | #FEFEFD | 0 | 0 | 1.52 | crown, bk7 |
| Glass (Soda-lime) | Crystal | 253,254,254 | #FDFEFE | 0 | 0 | 1.52 |  |
| Ice | Crystal | 252,254,255 | #FCFEFF | 0 | 0 | 1.3098 |  |
| Marble | Crystal | 235,230,225 | #EBE6E1 | 0 | 0 | 1.5 | sss |
| Quartz | Crystal | 255,255,255 | #FFFFFF | 0 | 0 | 1.54 |  |
| Salt | Crystal | 255,255,255 | #FFFFFF | 0 | 0.2 | 1.5441 |  |
| Sand | Crystal | 177,167,132 | #B1A784 | 0 | 1.0 | 1.5 |  |
| Sapphire | Crystal | 83,154,238 | #539AEE | 0 | 0 | 1.7682 |  |
| Snow | Crystal | 237,237,237 | #EDEDED | 0 | 0.5 | 1.3098 | ice |
| Blood (Deoxygenated) | Human | 172,0,0 | #AC0000 | 0 | 0 | 1.35 | liquid |
| Blood (Oxygenated) | Human | 210,10,16 | #D20A10 | 0 | 0 | 1.35 | liquid |
| Eye (Cornea) | Human | 255,255,255 | #FFFFFF | 0 | 0 | 1.376 |  |
| Eye (Lens) | Human | 255,255,255 | #FFFFFF | 0 | 0 | 1.386 |  |
| Eye (Sclera) | Human | 211,188,168 | #D3BCA8 | 0 | 0 | 1.4 |  |
| Skin I | Human | 237,209,196 | #EDD1C4 | 0 | 0.5 | 1.4 | epidermis, sss |
| Skin II | Human | 231,185,159 | #E7B99F | 0 | 0.5 | 1.4 | epidermis, sss |
| Skin III | Human | 207,176,158 | #CFB09E | 0 | 0.5 | 1.4 | epidermis, sss |
| Skin IV | Human | 176,131,101 | #B08365 | 0 | 0.5 | 1.4 | epidermis, sss |
| Skin V | Human | 145,107,79 | #916B4F | 0 | 0.5 | 1.4 | epidermis, sss |
| Skin VI | Human | 85,63,39 | #553F27 | 0 | 0.5 | 1.4 | epidermis, sss |
| Beer (Pale Lager) | Liquid | 242,228,197 | #F2E4C5 | 0 | 0 | 1.33 |  |
| Coffee | Liquid | 178,102,52 | #B26634 | 0 | 0 | 1.34 |  |
| Cola | Liquid | 161,119,82 | #A17752 | 0 | 0 | 1.3325 |  |
| Cooking Oil | Liquid | 223,216,85 | #DFD855 | 0 | 0 | 1.47 |  |
| Cream | Liquid | 252,243,221 | #FCF3DD | 0 | 0 | 1.348 | sss |
| Ethanol | Liquid | 255,255,255 | #FFFFFF | 0 | 0 | 1.362 | alcohol, vodka |
| Gasoline | Liquid | 255,252,206 | #FFFCCE | 0 | 0 | 1.427 | petrol, fuel |
| Honey (Liquid) | Liquid | 235,199,54 | #EBC736 | 0 | 0 | 1.504 |  |
| Juice (Apple) | Liquid | 238,227,199 | #EEE3C7 | 0 | 0 | 1.3325 |  |
| Juice (Cranberry) | Liquid | 212,166,144 | #D4A690 | 0 | 0 | 1.3325 |  |
| Juice (Grape) | Liquid | 159,85,65 | #9F5541 | 0 | 0 | 1.3325 |  |
| Juice (Ruby Grapefruit) | Liquid | 85,52,34 | #553422 | 0 | 0 | 1.3325 |  |
| Juice (White Grapefruit) | Liquid | 252,251,247 | #FCFBF7 | 0 | 0 | 1.3325 |  |
| Milk | Liquid | 233,233,215 | #E9E9D7 | 0 | 0 | 1.348 | sss |
| Petroleum | Liquid | 48,46,43 | #302E2B | 0 | 0 | 1.5 | oil, crude oil, sss |
| Vodka (40%) | Liquid | 255,255,255 | #FFFFFF | 0 | 0 | 1.3583 | alcohol, ethanol |
| Water | Liquid | 251,255,255 | #FBFFFF | 0 | 0 | 1.3325 |  |
| Wine (Red) | Liquid | 151,80,65 | #975041 | 0 | 0 | 1.3325 |  |
| Wine (White) | Liquid | 243,242,229 | #F3F2E5 | 0 | 0 | 1.3325 |  |
| Asphalt (Fresh) | Manmade | 58,57,56 | #3A3938 | 0 | 0.5 | 1.6 | tarmac, bitumen |
| Blackboard | Manmade | 56,56,56 | #383838 | 0 | 0.9 | 1.5 |  |
| Brick | Manmade | 140,87,70 | #8C5746 | 0 | 1.0 | 1.5 |  |
| Car Paint | Manmade | 89,89,89 | #595959 | 0 | 0 | 1.5 | acrylic, coat, lacquer |
| Cardboard | Manmade | 160,126,93 | #A07E5D | 0 | 0.5 | 1.5 | corrugated fiberboard |
| Cast Iron | Manmade | 46,45,45 | #2E2D2D | 1 | 0.3 |  |  |
| Clay | Manmade | 138,96,85 | #8A6055 | 0 | 0.5 | 1.5 | plasticine |
| Concrete | Manmade | 189,189,189 | #BDBDBD | 0 | 0.5 | 1.5 | cement |
| Gray Card | Manmade | 118,118,118 | #767676 | 0 | 0.9 | 1.5 | grey, middle gray |
| MIT Black | Manmade | 0,0,0 | #000000 | 0 | 1.0 | 1.5 |  |
| Musou Black | Manmade | 18,18,18 | #121212 | 0 | 1.0 | 1.5 |  |
| Office Paper | Manmade | 230,235,242 | #E6EBF2 | 0 | 0.8 | 1.5 |  |
| Polystyrene (Foam) | Manmade | 236,236,236 | #ECECEC | 0 | 0.5 | 1.6 | styrofoam |
| Porcelain | Manmade | 224,224,221 | #E0E0DD | 0 | 0 | 1.5 | vitreous china, ceramic |
| Rust | Manmade | 118,68,35 | #764423 | 0 | 1.0 | 1.5 | iron oxide |
| Spectralon | Manmade | 254,254,254 | #FEFEFE | 0 | 0.99 | 1.35 |  |
| Terracotta | Manmade | 196,127,93 | #C47F5D | 0 | 1.0 | 1.5 | clay |
| Tire | Manmade | 42,42,42 | #2A2A2A | 0 | 0.7 | 1.5 | tyre, rubber |
| Toilet Paper | Manmade | 235,236,229 | #EBECE5 | 0 | 1.0 | 1.5 |  |
| Toner (Black) | Manmade | 63,63,63 | #3F3F3F | 0 | 0.5 | 1.5 |  |
| Toothpaste | Manmade | 247,248,247 | #F7F8F7 | 0 | 0 | 1.5 |  |
| Whiteboard | Manmade | 240,239,227 | #F0EFE3 | 0 | 0 | 1.5 |  |
| Aluminum | Metal | 245,246,246 | #F5F6F6 | 1 | 0 |  | aluminium, mirror |
| Aluminum (Anodized Black) | Metal | 63,63,63 | #3F3F3F | 1 | 0.3 |  | aluminium |
| Aluminum (Anodized Blue) | Metal | 48,173,203 | #30ADCB | 1 | 0.3 |  | aluminium |
| Aluminum (Anodized Green) | Metal | 63,203,89 | #3FCB59 | 1 | 0.3 |  | aluminium |
| Aluminum (Anodized Orange) | Metal | 242,89,25 | #F25919 | 1 | 0.3 |  | aluminium |
| Aluminum (Anodized Purple) | Metal | 227,108,242 | #E36CF2 | 1 | 0.3 |  | aluminium |
| Aluminum (Anodized Red) | Metal | 203,0,0 | #CB0000 | 1 | 0.3 |  | aluminium |
| Aluminum (Anodized Yellow) | Metal | 203,170,0 | #CBAA00 | 1 | 0.3 |  | aluminium |
| Beryllium | Metal | 194,193,193 | #C2C1C1 | 1 | 0 |  |  |
| Brass | Metal | 245,228,174 | #F5E4AE | 1 | 0 |  |  |
| Cesium | Metal | 220,196,134 | #DCC486 | 1 | 0 |  | caesium |
| Chromium | Metal | 211,216,218 | #D3D8DA | 1 | 0 |  | chrome |
| Cobalt | Metal | 218,218,214 | #DADAD6 | 1 | 0 |  |  |
| Copper | Metal | 247,207,191 | #F7CFBF | 1 | 0 |  |  |
| Germanium | Metal | 188,190,182 | #BCBEB6 | 1 | 0 |  |  |
| Gold | Metal | 255,228,150 | #FFE496 | 1 | 0 |  |  |
| Iridium | Metal | 224,222,218 | #E0DEDA | 1 | 0 |  |  |
| Iron | Metal | 192,190,187 | #C0BEBB | 1 | 0 |  |  |
| Lead | Metal | 207,209,217 | #CFD1D9 | 1 | 0 |  |  |
| Lithium | Metal | 245,242,232 | #F5F2E8 | 1 | 0 |  |  |
| Magnesium | Metal | 250,250,249 | #FAFAF9 | 1 | 0 |  |  |
| Manganese | Metal | 204,202,199 | #CCCAC7 | 1 | 0 |  |  |
| Mercury | Metal | 229,229,228 | #E5E5E4 | 1 | 0 |  | liquid |
| Molybdenum | Metal | 202,205,203 | #CACDCB | 1 | 0 |  |  |
| Nickel | Metal | 217,209,198 | #D9D1C6 | 1 | 0 |  |  |
| Palladium | Metal | 222,218,213 | #DEDAD5 | 1 | 0 |  |  |
| Platinum | Metal | 227,222,215 | #E3DED7 | 1 | 0 |  |  |
| Potassium | Metal | 253,250,244 | #FDFAF4 | 1 | 0 |  |  |
| Rubidium | Metal | 246,238,224 | #F6EEE0 | 1 | 0 |  |  |
| Silicon | Metal | 159,164,175 | #9FA4AF | 1 | 0 |  |  |
| Silver | Metal | 254,253,252 | #FEFDFC | 1 | 0 |  | mirror |
| Sodium | Metal | 252,251,248 | #FCFBF8 | 1 | 0 |  |  |
| Stainless Steel | Metal | 214,209,203 | #D6D1CB | 1 | 0 |  |  |
| Titanium | Metal | 177,170,162 | #B1AAA2 | 1 | 0 |  |  |
| Titanium (Anodized) | Metal | 177,170,162 | #B1AAA2 | 1 | 0 |  |  |
| Tungsten | Metal | 194,193,191 | #C2C1BF | 1 | 0 |  |  |
| Vanadium | Metal | 193,192,195 | #C1C0C3 | 1 | 0 |  |  |
| Zinc | Metal | 232,237,239 | #E8EDEF | 1 | 0 |  |  |
| Amber | Organic | 235,146,53 | #EB9235 | 0 | 0 | 1.5 |  |
| Banana | Organic | 208,193,94 | #D0C15E | 0 | 0.5 | 1.5 |  |
| Bone | Organic | 230,230,213 | #E6E6D5 | 0 | 0.9 | 1.5 | skeleton |
| Carrot | Organic | 220,115,45 | #DC732D | 0 | 0.5 | 1.5 |  |
| Charcoal | Organic | 39,39,39 | #272727 | 0 | 1.0 | 1.5 |  |
| Chocolate | Organic | 112,85,69 | #705545 | 0 | 0.5 | 1.5 |  |
| Egg Shell (Brown) | Organic | 186,136,98 | #BA8862 | 0 | 0.9 | 1.5 |  |
| Egg Shell (White) | Organic | 205,207,208 | #CDCFD0 | 0 | 0.9 | 1.5 |  |
| Grass | Organic | 91,102,57 | #5B6639 | 0 | 0.5 | 1.5 |  |
| Honey (Crystallized) | Organic | 179,153,27 | #B3991B | 0 | 0.3 | 1.504 |  |
| Ketchup | Organic | 113,18,7 | #711207 | 0 | 0.1 | 1.3 | liquid, sss |
| Lemon | Organic | 206,163,60 | #CEA33C | 0 | 0.5 | 1.5 |  |
| Orange | Organic | 206,125,25 | #CE7D19 | 0 | 0.5 | 1.5 |  |
| Pearl | Organic | 231,225,218 | #E7E1DA | 0 | 0.35 | 1.68 | nacre, sss |
| Soap Bubble | Organic | 255,255,255 | #FFFFFF | 0 | 0 | 1 |  |
| Plastic (Acrylic) | Plastic | 255,255,255 | #FFFFFF | 0 | 0 | 1.4905 | pmma, plexi, polymethyl methacrylate |
| Plastic (PC) | Plastic | 255,255,255 | #FFFFFF | 0 | 0 | 1.5848 | polycarbonate |
| Plastic (PET) | Plastic | 255,255,255 | #FFFFFF | 0 | 0 | 1.575 | polyethylene terephthalate |
| Plastic (PLA) | Plastic | 255,255,255 | #FFFFFF | 0 | 0 | 1.4586 | polylactic acid |
| Plastic (PP) | Plastic | 255,255,255 | #FFFFFF | 0 | 0 | 1.492 | polypropylene |
| Plastic (PUR) | Plastic | 255,255,255 | #FFFFFF | 0 | 0 | 1.6 | acrylic, coat, car paint, lacquer, polyurethane |
| Plastic (PVC) | Plastic | 255,255,255 | #FFFFFF | 0 | 0 | 1.542 | polyvinyl chloride |
