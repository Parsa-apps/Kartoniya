/// Compile-time store identity; native Gradle checks this against its adapter.
const bool isBazaarDistribution =
    String.fromEnvironment('KARTONIYA_DISTRIBUTION', defaultValue: 'myket') ==
        'bazaar';
const String distributionStoreName = isBazaarDistribution ? 'بازار' : 'مایکت';
