import 'package:flutter/material.dart';

import '../domain/place_category.dart';

IconData categoryIcon(PlaceCategory c) => switch (c) {
      PlaceCategory.grocery => Icons.local_grocery_store_outlined,
      PlaceCategory.pharmacy => Icons.local_pharmacy_outlined,
      PlaceCategory.school => Icons.school_outlined,
      PlaceCategory.busStop => Icons.directions_bus_outlined,
      PlaceCategory.atm => Icons.local_atm,
      PlaceCategory.bank => Icons.account_balance_outlined,
      PlaceCategory.hospital => Icons.local_hospital_outlined,
      PlaceCategory.fuel => Icons.local_gas_station_outlined,
      PlaceCategory.restaurant => Icons.restaurant,
      PlaceCategory.cafe => Icons.local_cafe_outlined,
      PlaceCategory.mosque => Icons.mosque_outlined,
      PlaceCategory.postOffice => Icons.local_post_office_outlined,
      PlaceCategory.park => Icons.park_outlined,
    };
