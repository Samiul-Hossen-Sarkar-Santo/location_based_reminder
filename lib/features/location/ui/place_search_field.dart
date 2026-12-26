import 'dart:async';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../../../app/app_scope.dart';
import '../../../core/l10n/strings.dart';
import '../data/place_search.dart';

/// Search box with results listed underneath. Searches as you type (after
/// a short pause) and says so plainly when there is no internet.
class PlaceSearchField extends StatefulWidget {
  const PlaceSearchField({super.key, required this.onSelected, this.nearLat, this.nearLng});

  final ValueChanged<PlaceResult> onSelected;
  final double? nearLat;
  final double? nearLng;

  @override
  State<PlaceSearchField> createState() => _PlaceSearchFieldState();
}

class _PlaceSearchFieldState extends State<PlaceSearchField> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<PlaceSuggestion> _results = const [];
  // One Google billing session per search: typing until a place is picked.
  String _session = const Uuid().v4();
  bool _loading = false;
  bool _offline = false;
  bool _rejected = false; // With [_offline]: Google refused, not a lost connection.
  bool _searched = false;
  int _generation = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String text) {
    _debounce?.cancel();
    if (text.trim().length < 3) {
      setState(() {
        _results = const [];
        _searched = false;
        _offline = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 600), () => _search(text));
  }

  Future<void> _search(String text) async {
    final app = AppScope.read(context);
    final gen = ++_generation;
    setState(() => _loading = true);
    try {
      final results = await app.placeSearch.suggest(
        text,
        sessionToken: _session,
        language: app.settings.language.code,
        nearLat: widget.nearLat,
        nearLng: widget.nearLng,
      );
      if (!mounted || gen != _generation) return;
      setState(() {
        _results = results;
        _offline = false;
        _searched = true;
      });
    } catch (e) {
      debugPrint('Place search failed: $e');
      if (!mounted || gen != _generation) return;
      setState(() {
        _results = const [];
        _offline = true;
        _rejected = e is PlaceSearchRejected;
        _searched = true;
      });
    } finally {
      if (mounted && gen == _generation) setState(() => _loading = false);
    }
  }

  Future<void> _select(PlaceSuggestion r) async {
    final app = AppScope.read(context);
    FocusScope.of(context).unfocus();
    _debounce?.cancel();
    final gen = ++_generation;
    _controller.text = r.name;
    setState(() {
      _results = const [];
      _searched = false;
      _loading = true;
    });
    final session = _session;
    _session = const Uuid().v4();
    try {
      final place = await app.placeSearch.details(r, sessionToken: session, language: app.settings.language.code);
      if (!mounted || gen != _generation) return;
      widget.onSelected(place);
    } catch (e) {
      debugPrint('Place search failed: $e');
      if (!mounted || gen != _generation) return;
      setState(() {
        _offline = true;
        _rejected = e is PlaceSearchRejected;
        _searched = true;
      });
    } finally {
      if (mounted && gen == _generation) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _controller,
          onChanged: _onChanged,
          textInputAction: TextInputAction.search,
          onSubmitted: _search,
          decoration: InputDecoration(
            hintText: s.searchPlace,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _loading
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : null,
          ),
        ),
        if (_offline)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Icon(_rejected ? Icons.error_outline : Icons.cloud_off, size: 18, color: scheme.outline),
                const SizedBox(width: 8),
                Expanded(child: Text(_rejected ? s.searchUnavailable : s.searchOffline, style: TextStyle(color: scheme.onSurfaceVariant))),
              ],
            ),
          )
        else if (_searched && _results.isEmpty && !_loading)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(s.noResults, style: TextStyle(color: scheme.onSurfaceVariant)),
          ),
        if (_results.isNotEmpty)
          Card(
            margin: const EdgeInsets.only(top: 8),
            color: scheme.surfaceContainerHigh,
            child: Column(
              children: [
                for (final r in _results)
                  ListTile(
                    dense: true,
                    leading: const Icon(Icons.place_outlined),
                    title: Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(r.address, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () => _select(r),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
