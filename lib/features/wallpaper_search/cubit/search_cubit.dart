import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:haven/data/data.dart';
import 'package:haven/features/settings/cubit/settings_cubit.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:logging/logging.dart';

part 'search_state.dart';

class SearchCubit extends HydratedCubit<SearchState> {
  SearchCubit(this._wallhavenRepository, {SettingsCubit? settingsCubit})
      : _settingsCubit = settingsCubit,
        super(const SearchState());

  final WallhavenRepository _wallhavenRepository;
  final SettingsCubit? _settingsCubit;
  static final _logger = Logger('SearchCubit');
  int _requestId = 0;

  WallpaperQuery _applySettings(WallpaperQuery query) {
    final settings = _settingsCubit?.state;
    if (settings == null) return query;
    _wallhavenRepository.setProvider(
      settings.provider == ImageProviderSource.unsplash
          ? SearchProvider.unsplash
          : SearchProvider.wallhaven,
    );
    _wallhavenRepository.updateUnsplashAccessKey(
      settings.unsplashAccessKey.isEmpty ? null : settings.unsplashAccessKey,
    );
    return query.copyWith(
      atleast: settings.atleast,
      ratios: query.ratios.isEmpty ? 'landscape' : query.ratios,
    );
  }

  Future<void> fetchWallpaper({WallpaperQuery? wallQuery}) async {
    var query = _applySettings(wallQuery ?? state.wallQuery);

    if (!_wallhavenRepository.hasApiKey &&
        _wallhavenRepository.provider == SearchProvider.wallhaven &&
        query.purity.length == 3) {
      query = query.copyWith(
        purity: [query.purity[0], false, false],
      );
    }

    if (query.sorting == WallpaperSorting.random) {
      query = query.copyWith(
        seed: DateTime.now().millisecondsSinceEpoch.toRadixString(36),
      );
    }

    final requestId = ++_requestId;
    emit(state.copyWith(status: SearchStatus.loading, wallQuery: query));

    try {
      final wallpaperList = await _wallhavenRepository.searchWallpapers(query);
      if (requestId != _requestId || isClosed) return;
      emit(
        state.copyWith(
          status: SearchStatus.success,
          wallpaperList: wallpaperList,
          wallQuery: query,
        ),
      );
    } catch (e, s) {
      if (requestId != _requestId || isClosed) return;
      _logger.severe('Failed to fetch wallpapers', e, s);
      emit(state.copyWith(status: SearchStatus.failure));
    }
  }

  Future<void> search(String query) =>
      fetchWallpaper(wallQuery: state.wallQuery.copyWith(query: query, page: 1));

  Future<void> setSorting(WallpaperSorting sorting, {required String query}) =>
      fetchWallpaper(
        wallQuery: state.wallQuery.copyWith(
          sorting: sorting,
          query: query,
          page: 1,
        ),
      );

  Future<void> toggleCategory(int index, {required String query}) {
    final categories = List<bool>.from(state.wallQuery.category);
    categories[index] = !categories[index];
    return fetchWallpaper(
      wallQuery: state.wallQuery.copyWith(
        category: categories,
        query: query,
        page: 1,
      ),
    );
  }

  Future<void> togglePurity(int index, {required String query}) {
    final purity = List<bool>.from(state.wallQuery.purity);
    purity[index] = !purity[index];
    return fetchWallpaper(
      wallQuery: state.wallQuery.copyWith(
        purity: purity,
        query: query,
        page: 1,
      ),
    );
  }

  Future<void> goToPage(int page) =>
      fetchWallpaper(wallQuery: state.wallQuery.copyWith(page: page));

  Future<void> refresh({required String query}) =>
      fetchWallpaper(wallQuery: state.wallQuery.copyWith(query: query));

  @override
  SearchState fromJson(Map<String, dynamic> json) => SearchState.fromJson(json);

  @override
  Map<String, dynamic> toJson(SearchState state) => state.toJson();
}
