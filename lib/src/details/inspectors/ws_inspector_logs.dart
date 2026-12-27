part of 'debug_overlay_panel.dart';

class _WsInspectorLogs extends StatefulWidget {
  final NetworkDebugBus debugBus;
  final OnWsSelect? onWsSelect;
  const _WsInspectorLogs({required this.debugBus, this.onWsSelect});

  @override
  State<_WsInspectorLogs> createState() => __WsInspectorLogsState();
}

class __WsInspectorLogsState extends State<_WsInspectorLogs> {
  _WsFilter _filter = _WsFilter.all;
  final TextEditingController _searchController = TextEditingController();
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChange);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChange);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 6),
        _buildFilterHeader(),
        const SizedBox(height: 6),
        Expanded(
          child: AnimatedBuilder(
            animation: widget.debugBus,
            builder: (context, _) {
              final items = widget.debugBus.ws.where((e) {
                final matchesStatus = switch (_filter) {
                  _WsFilter.all => true,
                  _WsFilter.success => e.type != WsEventType.error,
                  _WsFilter.error => e.type == WsEventType.error,
                };
                if (!matchesStatus) return false;

                if (_searchText.isEmpty) return true;
                final url = e.url.toLowerCase();
                final data = e.data?.toString().toLowerCase() ?? '';
                return url.contains(_searchText) || data.contains(_searchText);
              }).toList();
              return _buildList(items);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilterHeader() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          _FilterDropdown<_WsFilter>(
            value: _filter,
            onChanged: (value) {
              setState(() => _filter = value);
            },
            options: const [
              _FilterOption(_WsFilter.all, 'All'),
              _FilterOption(_WsFilter.success, 'Success'),
              _FilterOption(_WsFilter.error, 'Error'),
            ],
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _LogSearchField(
              controller: _searchController,
              hintText: 'Search URL / Data',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<WsLogEvent> items) {
    if (items.isEmpty) {
      return const Center(
        child: Text('No WS logs', style: InspectorTextStyles.body),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemBuilder: (_, i) {
        final e = items[i];
        return _LogTile(
          onTap: () async {
            if (widget.onWsSelect != null) {
              await widget.onWsSelect!(e);
            }
          },
          children: [
            Row(
              spacing: 6,
              children: [
                InspectorPill(
                  e.type.name.toUpperCase(),
                  InspectorColors.wsEventColor(e.type),
                  style: InspectorTextStyles.caption2,
                  horizontalPadding: 6,
                ),
                Expanded(
                  child: Text(
                    e.url,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: InspectorTextStyles.body2,
                  ),
                ),
              ],
            ),
            if (e.data != null)
              Text(
                '${e.data}'.replaceAll('\n', ' '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: InspectorTextStyles.caption,
              ),
          ],
        );
      },
      itemCount: items.length,
    );
  }

  void _onSearchChange() {
    setState(() {
      _searchText = _searchController.text.trim().toLowerCase();
    });
  }
}
