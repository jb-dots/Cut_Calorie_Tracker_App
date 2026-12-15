import 'macro_estimator.dart';

class FoodLookupItem {
  final String name;
  final double calPer100;
  final double? carbsPer100;
  final double? fatsPer100;
  final double? proteinPer100;

  const FoodLookupItem({
    required this.name,
    required this.calPer100,
    this.carbsPer100,
    this.fatsPer100,
    this.proteinPer100,
  });

  double get resolvedCarbsPer100 {
    if (carbsPer100 != null) return carbsPer100!;
    return MacroEstimator.estimate(
      caloriesPer100: calPer100,
      foodName: name,
    ).carbsPer100;
  }

  double get resolvedFatsPer100 {
    if (fatsPer100 != null) return fatsPer100!;
    return MacroEstimator.estimate(
      caloriesPer100: calPer100,
      foodName: name,
    ).fatsPer100;
  }

  double get resolvedProteinPer100 {
    if (proteinPer100 != null) return proteinPer100!;
    return MacroEstimator.estimate(
      caloriesPer100: calPer100,
      foodName: name,
    ).proteinPer100;
  }
}

class FoodLookupService {
  static const List<FoodLookupItem> _foods = [
    // Filipino staples and rice variants
    FoodLookupItem(name: 'White rice (cooked)', calPer100: 130, carbsPer100: 28.2, fatsPer100: 0.3, proteinPer100: 2.7),
    FoodLookupItem(name: 'Java rice', calPer100: 170),
    FoodLookupItem(name: 'Garlic rice (sinangag)', calPer100: 180),
    FoodLookupItem(name: 'Fried rice (Filipino style)', calPer100: 190),
    FoodLookupItem(name: 'Adobo rice', calPer100: 195),
    FoodLookupItem(name: 'Champorado', calPer100: 130),
    FoodLookupItem(name: 'Arroz caldo', calPer100: 85),
    FoodLookupItem(name: 'Lugaw', calPer100: 70),
    FoodLookupItem(name: 'Goto', calPer100: 95),
    FoodLookupItem(name: 'Pandesal', calPer100: 275),
    FoodLookupItem(name: 'Ensaymada', calPer100: 360),
    FoodLookupItem(name: 'Pan de coco', calPer100: 330),
    FoodLookupItem(name: 'Monay bread', calPer100: 300),

    // Filipino ulam (meat and seafood)
    FoodLookupItem(name: 'Chicken adobo', calPer100: 205),
    FoodLookupItem(name: 'Pork adobo', calPer100: 290),
    FoodLookupItem(name: 'Adobong pusit', calPer100: 140),
    FoodLookupItem(name: 'Chicken afritada', calPer100: 165),
    FoodLookupItem(name: 'Chicken menudo', calPer100: 175),
    FoodLookupItem(name: 'Pork menudo', calPer100: 220),
    FoodLookupItem(name: 'Mechado', calPer100: 210),
    FoodLookupItem(name: 'Caldereta beef', calPer100: 230),
    FoodLookupItem(name: 'Caldereta goat', calPer100: 205),
    FoodLookupItem(name: 'Bicol express', calPer100: 280),
    FoodLookupItem(name: 'Dinuguan', calPer100: 195),
    FoodLookupItem(name: 'Kare-kare', calPer100: 250),
    FoodLookupItem(name: 'Lechon kawali', calPer100: 420),
    FoodLookupItem(name: 'Crispy pata', calPer100: 480),
    FoodLookupItem(name: 'Pork sisig', calPer100: 310),
    FoodLookupItem(name: 'Chicken sisig', calPer100: 225),
    FoodLookupItem(name: 'Inihaw na liempo', calPer100: 390),
    FoodLookupItem(name: 'Inihaw na manok', calPer100: 220),
    FoodLookupItem(name: 'Inasal chicken (skin-on)', calPer100: 240),
    FoodLookupItem(name: 'Bangus belly (fried)', calPer100: 280),
    FoodLookupItem(name: 'Bangus (grilled)', calPer100: 185),
    FoodLookupItem(name: 'Daing na bangus', calPer100: 250),
    FoodLookupItem(name: 'Tinapa', calPer100: 220),
    FoodLookupItem(name: 'Tuyo', calPer100: 290),
    FoodLookupItem(name: 'Danggit', calPer100: 320),
    FoodLookupItem(name: 'Galunggong (fried)', calPer100: 220),
    FoodLookupItem(name: 'Tilapia (fried)', calPer100: 240),
    FoodLookupItem(name: 'Tilapia (grilled)', calPer100: 160),
    FoodLookupItem(name: 'Sardinas in tomato sauce', calPer100: 180),
    FoodLookupItem(name: 'Corned beef (canned)', calPer100: 250),
    FoodLookupItem(name: 'Meat loaf (canned)', calPer100: 260),
    FoodLookupItem(name: 'Spam', calPer100: 315),
    FoodLookupItem(name: 'Luncheon meat', calPer100: 300),
    FoodLookupItem(name: 'Longganisa', calPer100: 330),
    FoodLookupItem(name: 'Tocino', calPer100: 300),
    FoodLookupItem(name: 'Beef tapa', calPer100: 270),
    FoodLookupItem(name: 'Chicken tocino', calPer100: 220),

    // Filipino soups and noodle dishes
    FoodLookupItem(name: 'Sinigang na baboy', calPer100: 120),
    FoodLookupItem(name: 'Sinigang na hipon', calPer100: 90),
    FoodLookupItem(name: 'Sinigang na bangus', calPer100: 110),
    FoodLookupItem(name: 'Nilagang baka', calPer100: 145),
    FoodLookupItem(name: 'Bulalo', calPer100: 170),
    FoodLookupItem(name: 'Tinola', calPer100: 95),
    FoodLookupItem(name: 'Sopas', calPer100: 125),
    FoodLookupItem(name: 'Mami noodles', calPer100: 140),
    FoodLookupItem(name: 'Pancit bihon', calPer100: 170),
    FoodLookupItem(name: 'Pancit canton (stir-fried)', calPer100: 210),
    FoodLookupItem(name: 'Lomi', calPer100: 160),
    FoodLookupItem(name: 'Palabok', calPer100: 205),
    FoodLookupItem(name: 'Batchoy', calPer100: 140),
    FoodLookupItem(name: 'La paz batchoy', calPer100: 150),

    // Filipino vegetables and sides
    FoodLookupItem(name: 'Pinakbet', calPer100: 80),
    FoodLookupItem(name: 'Ginisang monggo', calPer100: 110),
    FoodLookupItem(name: 'Ginataang kalabasa at sitaw', calPer100: 120),
    FoodLookupItem(name: 'Laing', calPer100: 160),
    FoodLookupItem(name: 'Tortang talong', calPer100: 145),
    FoodLookupItem(name: 'Ukoy', calPer100: 230),
    FoodLookupItem(name: 'Lumpiang shanghai', calPer100: 290),
    FoodLookupItem(name: 'Lumpiang sariwa', calPer100: 120),
    FoodLookupItem(name: 'Fresh lumpia', calPer100: 120),
    FoodLookupItem(name: 'Tokwa and baboy', calPer100: 220),
    FoodLookupItem(name: 'Kangkong with bagoong', calPer100: 95),
    FoodLookupItem(name: 'Atsarang papaya', calPer100: 85),
    FoodLookupItem(name: 'Ensaladang talong', calPer100: 70),

    // Filipino desserts and snacks
    FoodLookupItem(name: 'Leche flan', calPer100: 300),
    FoodLookupItem(name: 'Halo-halo', calPer100: 150),
    FoodLookupItem(name: 'Ube halaya', calPer100: 270),
    FoodLookupItem(name: 'Maja blanca', calPer100: 220),
    FoodLookupItem(name: 'Bibingka', calPer100: 290),
    FoodLookupItem(name: 'Puto', calPer100: 220),
    FoodLookupItem(name: 'Kutsinta', calPer100: 180),
    FoodLookupItem(name: 'Sapin-sapin', calPer100: 280),
    FoodLookupItem(name: 'Turon', calPer100: 250),
    FoodLookupItem(name: 'Banana cue', calPer100: 240),
    FoodLookupItem(name: 'Camote cue', calPer100: 210),
    FoodLookupItem(name: 'Bilo-bilo', calPer100: 170),
    FoodLookupItem(name: 'Ginataang bilo-bilo', calPer100: 180),
    FoodLookupItem(name: 'Cassava cake', calPer100: 290),
    FoodLookupItem(name: 'Buko pandan', calPer100: 165),
    FoodLookupItem(name: 'Mais con yelo', calPer100: 140),
    FoodLookupItem(name: 'Taho', calPer100: 85),

    // Filipino street foods
    FoodLookupItem(name: 'Kwek-kwek', calPer100: 240),
    FoodLookupItem(name: 'Tokneneng', calPer100: 230),
    FoodLookupItem(name: 'Fish ball', calPer100: 210),
    FoodLookupItem(name: 'Squid ball', calPer100: 225),
    FoodLookupItem(name: 'Chicken ball', calPer100: 220),
    FoodLookupItem(name: 'Kikiam', calPer100: 255),
    FoodLookupItem(name: 'Calamares street style', calPer100: 260),
    FoodLookupItem(name: 'Isaw manok', calPer100: 285),
    FoodLookupItem(name: 'Isaw baboy', calPer100: 330),
    FoodLookupItem(name: 'Betamax', calPer100: 140),
    FoodLookupItem(name: 'Adidas chicken feet', calPer100: 215),
    FoodLookupItem(name: 'Helmet chicken head', calPer100: 230),
    FoodLookupItem(name: 'Walkman pig ears', calPer100: 295),
    FoodLookupItem(name: 'Proben', calPer100: 265),
    FoodLookupItem(name: 'Banana q', calPer100: 240),
    FoodLookupItem(name: 'Kamote q', calPer100: 210),
    FoodLookupItem(name: 'Maruya', calPer100: 260),
    FoodLookupItem(name: 'Carioca', calPer100: 280),
    FoodLookupItem(name: 'Palitaw', calPer100: 230),
    FoodLookupItem(name: 'Puto bumbong', calPer100: 250),
    FoodLookupItem(name: 'Bibingkang galapong', calPer100: 290),
    FoodLookupItem(name: 'Siomai street style', calPer100: 220),
    FoodLookupItem(name: 'Siopao asado', calPer100: 250),
    FoodLookupItem(name: 'Turon with langka', calPer100: 260),
    FoodLookupItem(name: 'Dirty ice cream', calPer100: 190),
    FoodLookupItem(name: 'Sorbetes', calPer100: 195),
    FoodLookupItem(name: 'Balut', calPer100: 185),
    FoodLookupItem(name: 'Penoy', calPer100: 165),

    // Fast food and chain-style items common in PH
    FoodLookupItem(name: 'Fast food fried chicken', calPer100: 280),
    FoodLookupItem(name: 'Fast food spicy fried chicken', calPer100: 295),
    FoodLookupItem(name: 'Fast food chickenjoy style', calPer100: 290),
    FoodLookupItem(name: 'Fast food burger steak', calPer100: 250),
    FoodLookupItem(name: 'Fast food gravy', calPer100: 95),
    FoodLookupItem(name: 'Fast food burger', calPer100: 270),
    FoodLookupItem(name: 'Fast food cheeseburger', calPer100: 295),
    FoodLookupItem(name: 'Fast food bacon burger', calPer100: 320),
    FoodLookupItem(name: 'Fast food spaghetti sweet style', calPer100: 180),
    FoodLookupItem(name: 'Fast food palabok', calPer100: 210),
    FoodLookupItem(name: 'Fast food fries', calPer100: 320),
    FoodLookupItem(name: 'Fast food sundae', calPer100: 210),
    FoodLookupItem(name: 'Fast food peach mango pie style', calPer100: 300),
    FoodLookupItem(name: 'Fast food chicken sandwich', calPer100: 275),
    FoodLookupItem(name: 'Fast food breakfast tocino meal', calPer100: 220),
    FoodLookupItem(name: 'Fast food breakfast longganisa meal', calPer100: 250),
    FoodLookupItem(name: 'Fast food breakfast tapa meal', calPer100: 235),
    FoodLookupItem(name: 'Fast food hotdog sandwich', calPer100: 290),
    FoodLookupItem(name: 'Pizza (fast food)', calPer100: 285),
    FoodLookupItem(name: 'Fried chicken skin', calPer100: 560),
    FoodLookupItem(name: 'Shawarma rice (fast food)', calPer100: 200),
    FoodLookupItem(name: 'Kebab rice bowl', calPer100: 190),
    FoodLookupItem(name: 'Milk tea with pearls', calPer100: 105),
    FoodLookupItem(name: 'Iced coffee sweetened', calPer100: 75),

    // Mang Inasal inspired menu items
    FoodLookupItem(name: 'Mang Inasal chicken inasal pecho', calPer100: 235),
    FoodLookupItem(name: 'Mang Inasal chicken inasal paa', calPer100: 255),
    FoodLookupItem(name: 'Mang Inasal chicken oil rice', calPer100: 185),
    FoodLookupItem(name: 'Mang Inasal java rice', calPer100: 178),
    FoodLookupItem(name: 'Mang Inasal palabok', calPer100: 210),
    FoodLookupItem(name: 'Mang Inasal pork sisig', calPer100: 305),
    FoodLookupItem(name: 'Mang Inasal bangus sisig', calPer100: 225),
    FoodLookupItem(name: 'Mang Inasal liempo', calPer100: 390),
    FoodLookupItem(name: 'Mang Inasal lumpiang togue', calPer100: 190),
    FoodLookupItem(name: 'Mang Inasal halo-halo regular', calPer100: 165),
    FoodLookupItem(name: 'Mang Inasal crema de leche halo-halo', calPer100: 215),
    FoodLookupItem(name: 'Mang Inasal extra chicken oil', calPer100: 880),
    FoodLookupItem(name: 'Mang Inasal sinigang soup', calPer100: 40),
    FoodLookupItem(name: 'Mang Inasal softdrink regular', calPer100: 43, carbsPer100: 10.8, fatsPer100: 0, proteinPer100: 0),

    // Canned foods
    FoodLookupItem(name: 'Century Tuna flakes in oil', calPer100: 215),
    FoodLookupItem(name: 'Century Tuna hot and spicy', calPer100: 210),
    FoodLookupItem(name: 'San Marino corned tuna', calPer100: 205),
    FoodLookupItem(name: 'Mega Sardines in tomato sauce', calPer100: 180),
    FoodLookupItem(name: '555 Sardines in tomato sauce', calPer100: 182),
    FoodLookupItem(name: 'Ligo Sardines in tomato sauce', calPer100: 185),
    FoodLookupItem(name: 'Youngs Town Sardines', calPer100: 178),
    FoodLookupItem(name: 'Rose Bowl Sardines', calPer100: 176),
    FoodLookupItem(name: 'Highlands corned beef', calPer100: 245),
    FoodLookupItem(name: 'Argentina corned beef', calPer100: 252),
    FoodLookupItem(name: 'Delimondo corned beef', calPer100: 275),
    FoodLookupItem(name: 'Purefoods corned beef', calPer100: 248),
    FoodLookupItem(name: 'CDO corned beef', calPer100: 250),
    FoodLookupItem(name: 'Argentina meat loaf', calPer100: 260),
    FoodLookupItem(name: 'CDO meat loaf', calPer100: 258),
    FoodLookupItem(name: 'Purefoods luncheon meat', calPer100: 300),
    FoodLookupItem(name: 'Maling luncheon meat', calPer100: 305),
    FoodLookupItem(name: 'Spam classic', calPer100: 315),
    FoodLookupItem(name: 'Libbys vienna sausage', calPer100: 290),
    FoodLookupItem(name: 'Palm corned beef', calPer100: 255),
    FoodLookupItem(name: 'Hunt pork and beans', calPer100: 120),
    FoodLookupItem(name: 'Campbells mushroom soup', calPer100: 75),
    FoodLookupItem(name: 'Nestle carnation evaporated milk', calPer100: 134, carbsPer100: 10, fatsPer100: 7.6, proteinPer100: 6.8),
    FoodLookupItem(name: 'Angel condensed milk', calPer100: 321, carbsPer100: 54.4, fatsPer100: 8.7, proteinPer100: 7.9),
    FoodLookupItem(name: 'Alaska condensed milk', calPer100: 325, carbsPer100: 54.4, fatsPer100: 8.7, proteinPer100: 7.9),
    FoodLookupItem(name: 'Del Monte fruit cocktail', calPer100: 95),
    FoodLookupItem(name: 'Dole pineapple tidbits in syrup', calPer100: 88),

    // Junk foods and packaged snacks
    FoodLookupItem(name: 'Piattos cheese chips', calPer100: 540),
    FoodLookupItem(name: 'Nova chips', calPer100: 520),
    FoodLookupItem(name: 'V-Cut potato chips', calPer100: 545),
    FoodLookupItem(name: 'Clover chips', calPer100: 535),
    FoodLookupItem(name: 'Roller Coaster chips', calPer100: 530),
    FoodLookupItem(name: 'Chippy barbecue', calPer100: 525),
    FoodLookupItem(name: 'Oishi prawn crackers', calPer100: 500),
    FoodLookupItem(name: 'Oishi ribbed cracklings', calPer100: 545),
    FoodLookupItem(name: 'Boy Bawang cornick garlic', calPer100: 510),
    FoodLookupItem(name: 'Nagaraya cracker nuts', calPer100: 560),
    FoodLookupItem(name: 'Ding Dong mixed nuts', calPer100: 565),
    FoodLookupItem(name: 'Cheezy cheese snack', calPer100: 530),
    FoodLookupItem(name: 'Moby chocolate puffs', calPer100: 520),
    FoodLookupItem(name: 'Hansel premium sandwich', calPer100: 490),
    FoodLookupItem(name: 'Fudgee Barr chocolate cake bar', calPer100: 410),
    FoodLookupItem(name: 'Rebisco crackers', calPer100: 460),
    FoodLookupItem(name: 'SkyFlakes crackers', calPer100: 440),
    FoodLookupItem(name: 'Oreos original', calPer100: 480),
    FoodLookupItem(name: 'Pringles original', calPer100: 535),
    FoodLookupItem(name: 'Lay\'s classic chips', calPer100: 536),
    FoodLookupItem(name: 'Doritos nacho cheese', calPer100: 500),
    FoodLookupItem(name: 'Cheetos crunchy', calPer100: 560),
    FoodLookupItem(name: 'Snickers bar', calPer100: 488),
    FoodLookupItem(name: 'KitKat', calPer100: 518),
    FoodLookupItem(name: 'M&M\'s milk chocolate', calPer100: 500),
    FoodLookupItem(name: 'Coca-Cola regular', calPer100: 42, carbsPer100: 10.6, fatsPer100: 0, proteinPer100: 0),
    FoodLookupItem(name: 'Pepsi regular', calPer100: 41, carbsPer100: 10.3, fatsPer100: 0, proteinPer100: 0),
    FoodLookupItem(name: 'Mountain Dew', calPer100: 45, carbsPer100: 11.3, fatsPer100: 0, proteinPer100: 0),
    FoodLookupItem(name: 'Royal Tru-Orange', calPer100: 46, carbsPer100: 11.5, fatsPer100: 0, proteinPer100: 0),
    FoodLookupItem(name: 'Sprite regular', calPer100: 42, carbsPer100: 10.5, fatsPer100: 0, proteinPer100: 0),

    // More desserts and sweets
    FoodLookupItem(name: 'Mango float', calPer100: 260),
    FoodLookupItem(name: 'Brazo de mercedes', calPer100: 310),
    FoodLookupItem(name: 'Yema cake', calPer100: 360),
    FoodLookupItem(name: 'Silvanas', calPer100: 520),
    FoodLookupItem(name: 'Sans rival', calPer100: 500),
    FoodLookupItem(name: 'Buko pie', calPer100: 330),
    FoodLookupItem(name: 'Egg pie', calPer100: 300),
    FoodLookupItem(name: 'Ube cake', calPer100: 320),
    FoodLookupItem(name: 'Chocolate cake', calPer100: 390),
    FoodLookupItem(name: 'Mocha cake', calPer100: 360),
    FoodLookupItem(name: 'Cheesecake', calPer100: 321),
    FoodLookupItem(name: 'Donut glazed', calPer100: 400),
    FoodLookupItem(name: 'Cinnamon roll', calPer100: 408),
    FoodLookupItem(name: 'Brownie', calPer100: 466),
    FoodLookupItem(name: 'Banoffee pie', calPer100: 350),
    FoodLookupItem(name: 'Ice cream vanilla', calPer100: 207),
    FoodLookupItem(name: 'Ice cream chocolate', calPer100: 216),
    FoodLookupItem(name: 'Red ribbon black forest cake', calPer100: 355),
    FoodLookupItem(name: 'Goldilocks polvoron', calPer100: 510),

    // General foods kept for broader matching
    FoodLookupItem(name: 'Brown rice (cooked)', calPer100: 111, carbsPer100: 23, fatsPer100: 0.9, proteinPer100: 2.6),
    FoodLookupItem(name: 'Scrambled eggs', calPer100: 149, carbsPer100: 1.6, fatsPer100: 11, proteinPer100: 10),
    FoodLookupItem(name: 'Boiled egg', calPer100: 155, carbsPer100: 1.1, fatsPer100: 10.6, proteinPer100: 12.6),
    FoodLookupItem(name: 'Fried egg', calPer100: 196, carbsPer100: 0.8, fatsPer100: 14.8, proteinPer100: 13.6),
    FoodLookupItem(name: 'Chicken breast (skinless)', calPer100: 165, carbsPer100: 0, fatsPer100: 3.6, proteinPer100: 31),
    FoodLookupItem(name: 'Chicken thigh', calPer100: 209, carbsPer100: 0, fatsPer100: 10.9, proteinPer100: 26),
    FoodLookupItem(name: 'Ground beef (lean)', calPer100: 217, carbsPer100: 0, fatsPer100: 11.8, proteinPer100: 26.1),
    FoodLookupItem(name: 'Salmon', calPer100: 208, carbsPer100: 0, fatsPer100: 13.4, proteinPer100: 20.4),
    FoodLookupItem(name: 'Tuna (canned in water)', calPer100: 116, carbsPer100: 0, fatsPer100: 0.8, proteinPer100: 25.5),
    FoodLookupItem(name: 'Pork loin', calPer100: 242, carbsPer100: 0, fatsPer100: 13.9, proteinPer100: 27.3),
    FoodLookupItem(name: 'Tofu (firm)', calPer100: 144, carbsPer100: 2.8, fatsPer100: 8.7, proteinPer100: 17.3),
    FoodLookupItem(name: 'Tempeh', calPer100: 192, carbsPer100: 7.6, fatsPer100: 10.8, proteinPer100: 20.3),
    FoodLookupItem(name: 'Lentils (cooked)', calPer100: 116, carbsPer100: 20.1, fatsPer100: 0.4, proteinPer100: 9),
    FoodLookupItem(name: 'Black beans (cooked)', calPer100: 132, carbsPer100: 23.7, fatsPer100: 0.5, proteinPer100: 8.9),
    FoodLookupItem(name: 'Chickpeas (cooked)', calPer100: 164, carbsPer100: 27.4, fatsPer100: 2.6, proteinPer100: 8.9),
    FoodLookupItem(name: 'Oats (dry)', calPer100: 389, carbsPer100: 66.3, fatsPer100: 6.9, proteinPer100: 16.9),
    FoodLookupItem(name: 'Quinoa (cooked)', calPer100: 120, carbsPer100: 21.3, fatsPer100: 1.9, proteinPer100: 4.4),
    FoodLookupItem(name: 'Whole wheat bread', calPer100: 247, carbsPer100: 41.3, fatsPer100: 3.4, proteinPer100: 13),
    FoodLookupItem(name: 'White bread', calPer100: 265, carbsPer100: 49, fatsPer100: 3.2, proteinPer100: 9),
    FoodLookupItem(name: 'Pasta (cooked)', calPer100: 131, carbsPer100: 25, fatsPer100: 1.1, proteinPer100: 5),
    FoodLookupItem(name: 'Sweet potato (baked)', calPer100: 90, carbsPer100: 20.7, fatsPer100: 0.2, proteinPer100: 2),
    FoodLookupItem(name: 'Potato (boiled)', calPer100: 87, carbsPer100: 20.1, fatsPer100: 0.1, proteinPer100: 1.9),
    FoodLookupItem(name: 'Banana', calPer100: 89, carbsPer100: 22.8, fatsPer100: 0.3, proteinPer100: 1.1),
    FoodLookupItem(name: 'Apple', calPer100: 52, carbsPer100: 13.8, fatsPer100: 0.2, proteinPer100: 0.3),
    FoodLookupItem(name: 'Mango', calPer100: 60, carbsPer100: 15, fatsPer100: 0.4, proteinPer100: 0.8),
    FoodLookupItem(name: 'Avocado', calPer100: 160, carbsPer100: 8.5, fatsPer100: 14.7, proteinPer100: 2),
    FoodLookupItem(name: 'Blueberries', calPer100: 57, carbsPer100: 14.5, fatsPer100: 0.3, proteinPer100: 0.7),
    FoodLookupItem(name: 'Strawberries', calPer100: 32, carbsPer100: 7.7, fatsPer100: 0.3, proteinPer100: 0.7),
    FoodLookupItem(name: 'Broccoli (steamed)', calPer100: 35, carbsPer100: 7.2, fatsPer100: 0.4, proteinPer100: 2.4),
    FoodLookupItem(name: 'Carrot', calPer100: 41, carbsPer100: 9.6, fatsPer100: 0.2, proteinPer100: 0.9),
    FoodLookupItem(name: 'Spinach', calPer100: 23, carbsPer100: 3.6, fatsPer100: 0.4, proteinPer100: 2.9),
    FoodLookupItem(name: 'Tomato', calPer100: 18, carbsPer100: 3.9, fatsPer100: 0.2, proteinPer100: 0.9),
    FoodLookupItem(name: 'Cucumber', calPer100: 16, carbsPer100: 3.6, fatsPer100: 0.1, proteinPer100: 0.7),
    FoodLookupItem(name: 'Onion', calPer100: 40, carbsPer100: 9.3, fatsPer100: 0.1, proteinPer100: 1.1),
    FoodLookupItem(name: 'Olive oil', calPer100: 884, carbsPer100: 0, fatsPer100: 100, proteinPer100: 0),
    FoodLookupItem(name: 'Butter', calPer100: 717, carbsPer100: 0.1, fatsPer100: 81.1, proteinPer100: 0.9),
    FoodLookupItem(name: 'Peanut butter', calPer100: 588, carbsPer100: 20, fatsPer100: 50, proteinPer100: 25),
    FoodLookupItem(name: 'Almonds', calPer100: 579, carbsPer100: 21.6, fatsPer100: 49.9, proteinPer100: 21.2),
    FoodLookupItem(name: 'Walnuts', calPer100: 654, carbsPer100: 13.7, fatsPer100: 65.2, proteinPer100: 15.2),
    FoodLookupItem(name: 'Greek yogurt (plain)', calPer100: 59, carbsPer100: 3.6, fatsPer100: 0.4, proteinPer100: 10.2),
    FoodLookupItem(name: 'Milk (whole)', calPer100: 61, carbsPer100: 4.8, fatsPer100: 3.3, proteinPer100: 3.2),
    FoodLookupItem(name: 'Milk (skim)', calPer100: 34, carbsPer100: 5, fatsPer100: 0.1, proteinPer100: 3.4),
    FoodLookupItem(name: 'Cheddar cheese', calPer100: 403, carbsPer100: 1.3, fatsPer100: 33.1, proteinPer100: 24.9),
    FoodLookupItem(name: 'Cottage cheese', calPer100: 98, carbsPer100: 3.4, fatsPer100: 4.3, proteinPer100: 11.1),
    FoodLookupItem(name: 'Mozzarella', calPer100: 280, carbsPer100: 3.1, fatsPer100: 17.1, proteinPer100: 27.5),
    FoodLookupItem(name: 'Protein powder', calPer100: 400),
    FoodLookupItem(name: 'Whey isolate', calPer100: 370),
    FoodLookupItem(name: 'Dark chocolate', calPer100: 546),
    FoodLookupItem(name: 'Granola', calPer100: 471),
    FoodLookupItem(name: 'Corn flakes', calPer100: 357),
    FoodLookupItem(name: 'Pizza', calPer100: 266),
    FoodLookupItem(name: 'Burger patty', calPer100: 295),
    FoodLookupItem(name: 'French fries', calPer100: 312),
    FoodLookupItem(name: 'Sausage', calPer100: 301),
    FoodLookupItem(name: 'Bacon', calPer100: 541, carbsPer100: 1.4, fatsPer100: 41.8, proteinPer100: 37),
  ];

  static List<FoodLookupItem> search(String query, {int limit = 12}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return const [];
    }

    final q = _normalize(trimmed).trim();
    if (q.isEmpty) return const [];
    final aliasMatches = _aliasMatches(q);
    final starts = <FoodLookupItem>[];
    final contains = <FoodLookupItem>[];

    for (final item in _foods) {
      final name = _normalize(item.name);
      if (name.startsWith(q)) {
        starts.add(item);
      } else if (name.contains(q)) {
        contains.add(item);
      }
    }

    final results = _dedupeByName([
      ...aliasMatches,
      ...starts,
      ...contains,
    ]);
    if (results.length <= limit) {
      return results;
    }
    return results.sublist(0, limit);
  }

  static List<FoodLookupItem> _aliasMatches(String normalizedQuery) {
    if (normalizedQuery.isEmpty) {
      return const [];
    }

    final targetNames = <String>{};
    for (final entry in _aliases.entries) {
      if (_aliasMatchesQuery(entry.key, normalizedQuery)) {
        targetNames.addAll(entry.value);
      }
    }

    if (targetNames.isEmpty) {
      return const [];
    }

    final matches = <FoodLookupItem>[];
    for (final item in _foods) {
      if (targetNames.contains(item.name)) {
        matches.add(item);
      }
    }
    return matches;
  }

  /// Whole words only, so "milk" does not trigger the alias "mi". While the
  /// user is still typing, the start of a word is enough ("jolli").
  static bool _aliasMatchesQuery(String alias, String query) {
    if (' $query '.contains(' $alias ')) return true;
    return query.length >= 2 && ' $alias'.contains(' $query');
  }

  static List<FoodLookupItem> _dedupeByName(List<FoodLookupItem> items) {
    final seen = <String>{};
    final deduped = <FoodLookupItem>[];
    for (final item in items) {
      if (seen.add(item.name)) {
        deduped.add(item);
      }
    }
    return deduped;
  }

  static final Map<String, List<String>> _aliases = {
    _normalize('century'): [
      'Century Tuna flakes in oil',
      'Century Tuna hot and spicy',
    ],
    _normalize('century tuna'): [
      'Century Tuna flakes in oil',
      'Century Tuna hot and spicy',
    ],
    _normalize('san marino'): ['San Marino corned tuna'],
    _normalize('555'): ['555 Sardines in tomato sauce'],
    _normalize('ligo'): ['Ligo Sardines in tomato sauce'],
    _normalize('mega'): ['Mega Sardines in tomato sauce'],
    _normalize('yt'): ['Youngs Town Sardines'],
    _normalize('youngstown'): ['Youngs Town Sardines'],
    _normalize('rosebowl'): ['Rose Bowl Sardines'],
    _normalize('delimondo'): ['Delimondo corned beef'],
    _normalize('purefoods'): [
      'Purefoods corned beef',
      'Purefoods luncheon meat',
    ],
    _normalize('cdo'): [
      'CDO corned beef',
      'CDO meat loaf',
    ],
    _normalize('argentina'): [
      'Argentina corned beef',
      'Argentina meat loaf',
    ],
    _normalize('spam'): ['Spam classic', 'Spam'],
    _normalize('corned tuna'): ['San Marino corned tuna'],
    _normalize('corned beef'): [
      'Highlands corned beef',
      'Argentina corned beef',
      'Delimondo corned beef',
      'Purefoods corned beef',
      'CDO corned beef',
      'Palm corned beef',
      'Corned beef (canned)',
    ],
    _normalize('sardinas'): [
      'Mega Sardines in tomato sauce',
      '555 Sardines in tomato sauce',
      'Ligo Sardines in tomato sauce',
      'Youngs Town Sardines',
      'Rose Bowl Sardines',
      'Sardinas in tomato sauce',
    ],
    _normalize('sardines'): [
      'Mega Sardines in tomato sauce',
      '555 Sardines in tomato sauce',
      'Ligo Sardines in tomato sauce',
      'Youngs Town Sardines',
      'Rose Bowl Sardines',
      'Sardinas in tomato sauce',
    ],
    _normalize('kwek kwek'): ['Kwek-kwek'],
    _normalize('kwek'): ['Kwek-kwek'],
    _normalize('tokneneng'): ['Tokneneng'],
    _normalize('tokneneg'): ['Tokneneng'],
    _normalize('isaw'): ['Isaw manok', 'Isaw baboy'],
    _normalize('isaw chicken'): ['Isaw manok'],
    _normalize('isaw pork'): ['Isaw baboy'],
    _normalize('fishball'): ['Fish ball'],
    _normalize('squidball'): ['Squid ball'],
    _normalize('siomai'): ['Siomai street style'],
    _normalize('chickenjoy'): ['Fast food chickenjoy style'],
    _normalize('jabee'): ['Fast food chickenjoy style'],
    _normalize('jollibee'): ['Fast food chickenjoy style'],
    _normalize('mcdo'): ['Fast food burger', 'Fast food fries'],
    _normalize('mang inasal'): [
      'Mang Inasal chicken inasal pecho',
      'Mang Inasal chicken inasal paa',
      'Mang Inasal chicken oil rice',
      'Mang Inasal java rice',
      'Mang Inasal palabok',
      'Mang Inasal pork sisig',
      'Mang Inasal bangus sisig',
      'Mang Inasal liempo',
      'Mang Inasal lumpiang togue',
      'Mang Inasal halo-halo regular',
      'Mang Inasal crema de leche halo-halo',
    ],
    _normalize('mi'): [
      'Mang Inasal chicken inasal pecho',
      'Mang Inasal chicken inasal paa',
      'Mang Inasal chicken oil rice',
      'Mang Inasal java rice',
      'Mang Inasal palabok',
      'Mang Inasal halo-halo regular',
    ],
    _normalize('pecho'): ['Mang Inasal chicken inasal pecho'],
    _normalize('paa'): ['Mang Inasal chicken inasal paa'],
    _normalize('pm1'): ['Mang Inasal chicken inasal pecho'],
    _normalize('pm2'): ['Mang Inasal chicken inasal paa'],
    _normalize('chicken oil'): ['Mang Inasal extra chicken oil', 'Mang Inasal chicken oil rice'],
    _normalize('crema de leche'): ['Mang Inasal crema de leche halo-halo'],
    _normalize('dessert'): [
      'Leche flan',
      'Halo-halo',
      'Mang Inasal halo-halo regular',
      'Mang Inasal crema de leche halo-halo',
      'Mango float',
      'Brazo de mercedes',
      'Yema cake',
      'Sans rival',
      'Buko pie',
      'Cheesecake',
      'Brownie',
      'Ice cream vanilla',
    ],
    _normalize('sweets'): [
      'Mango float',
      'Yema cake',
      'Silvanas',
      'Donut glazed',
      'Brownie',
      'Banoffee pie',
      'Ice cream chocolate',
    ],
    _normalize('kfc'): [
      'Fast food fried chicken',
      'Fast food spicy fried chicken',
    ],
    _normalize('fries'): ['Fast food fries', 'French fries'],
    _normalize('piatos'): ['Piattos cheese chips'],
    _normalize('piattos'): ['Piattos cheese chips'],
    _normalize('nova'): ['Nova chips'],
    _normalize('vcut'): ['V-Cut potato chips'],
    _normalize('boy bawang'): ['Boy Bawang cornick garlic'],
    _normalize('dingdong'): ['Ding Dong mixed nuts'],
    _normalize('oreo'): ['Oreos original'],
    _normalize('kitkat'): ['KitKat'],
    _normalize('mm'): ['M&M\'s milk chocolate'],
    _normalize('mms'): ['M&M\'s milk chocolate'],
    _normalize('coke'): ['Coca-Cola regular'],
    _normalize('coca cola'): ['Coca-Cola regular'],
    _normalize('softdrinks'): [
      'Coca-Cola regular',
      'Pepsi regular',
      'Mountain Dew',
      'Royal Tru-Orange',
      'Sprite regular',
    ],
    _normalize('condensed'): [
      'Angel condensed milk',
      'Alaska condensed milk',
    ],
    _normalize('evaporated'): [
      'Nestle carnation evaporated milk',
    ],
  };

  static String _normalize(String input) {
    return input.toLowerCase().replaceAll(RegExp(r'[^a-z0-9 ]'), '');
  }
}
