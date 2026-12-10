## [Unreleased]

## [0.4.0] - 2026-12-10

### Fixed

- Raise `Textris::Delivery::Ovh::Error` when OVH refuses a request, instead of returning its error body as a response; the error exposes OVH's `status` and `reason`
- Instrument `deliver.textris_ovh` only for a message OVH accepted: a refused one no longer publishes an event without job ids

## [0.3.0] - 2026-12-08

### Changed

- Require Ruby 3.3 (3.1 and 3.2 reached their end of life) and activesupport 7.2, the oldest maintained Rails
- Test on Ruby 3.3, 3.4 and 4.0, and publish with Ruby 4.0

## [0.2.0] - 2026-12-08

### Added

- Instrument `deliver.textris_ovh` with the delivered message and the OVH job ids

## [0.1.4] - 2026-01-07

### Fixed

- Fix configuration method calls in instance methods by using explicit `self.class.` prefix

## [0.1.3] - 2026-01-06

### Fixed

- Add nokogiri version constraint to fix CI build on Ruby 3.1+ (net/ftp removed from stdlib)

## [0.1.2] - 2026-01-06

### Fixed

- Fix gemspec loading by removing textris dependency from version file

## [0.1.1] - 2026-01-06

### Fixed

- Rename VERSION to API_VERSION to avoid conflict with gem version constant
- Fix Configuration mixin: use extend for class methods instead of include
- Fix superclass mismatch TypeError for class Ovh
- Add textris gem as runtime dependency

## [0.1.0] - 2026-01-05

- Initial release of textris-delivery-ovh
- OVH SMS API integration via Faraday HTTP client
- Support for OVH API authentication (application key, secret, consumer key)
- SMS delivery through OVH service
- Configuration via Rails credentials or environment variables