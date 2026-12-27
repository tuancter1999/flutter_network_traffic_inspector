part of 'debug_overlay_panel.dart';

class _HttpInspectorLogs extends StatefulWidget {
  final OnHttpSelect onHttpSelect;
  const _HttpInspectorLogs({required this.onHttpSelect});

  @override
  State<_HttpInspectorLogs> createState() => _HttpInspectorLogsState();
}

class _HttpInspectorLogsState extends State<_HttpInspectorLogs> {
  final TextEditingController _searchController = TextEditingController();
  _HttpFilter _filter = _HttpFilter.all;
  String _searchText = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onChangeSearch);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onChangeSearch);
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
            animation: NetworkDebugBus.instance,
            builder: (context, _) {
              final filtered = NetworkDebugBus.instance.http.where((e) {
                final status = e.response?.statusCode;
                bool match = true;
                switch (_filter) {
                  case _HttpFilter.all:
                    match = true;
                    break;
                  case _HttpFilter.success:
                    match = status != null && status >= 200 && status < 400;
                    break;
                  case _HttpFilter.error:
                    match = e.hasError;
                    break;
                }
                if (!match) return false;
                if (_searchText.isEmpty) return true;
                final url = e.request.uri.toString().toLowerCase();
                return url.contains(_searchText);
              }).toList();
              return _buildList(filtered);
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
          _FilterDropdown<_HttpFilter>(
            value: _filter,
            onChanged: (value) {
              setState(() => _filter = value);
            },
            options: const [
              _FilterOption(_HttpFilter.all, 'All'),
              _FilterOption(_HttpFilter.success, 'Success'),
              _FilterOption(_HttpFilter.error, 'Error'),
            ],
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _LogSearchField(
              controller: _searchController,
              hintText: 'Search URL',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList(List<NetworkTrafficEntry> filtered) {
    if (filtered.isEmpty) {
      return const Center(
        child: Text('No HTTP logs', style: InspectorTextStyles.body),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemBuilder: (_, i) {
        return _HttpLogTile(entry: filtered[i], onTap: widget.onHttpSelect);
      },
      itemCount: filtered.length,
    );
  }

  void _onChangeSearch() {
    setState(() {
      _searchText = _searchController.text.trim().toLowerCase();
    });
  }
}

class _HttpLogTile extends StatelessWidget {
  final NetworkTrafficEntry entry;
  final OnHttpSelect onTap;
  const _HttpLogTile({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final method = entry.request.method;
    final url = entry.request.uri.toString();
    final status = entry.statusCode;
    final hasError = entry.hasError;
    final durationMs = entry.durationMs;
    return _LogTile(
      onTap: () => onTap(entry),
      children: [
        Row(
          spacing: 6,
          children: [
            InspectorPill(method, InspectorColors.methodColor(method)),
            InspectorPill(
              status?.toString() ?? (hasError ? 'ERR' : '…'),
              InspectorColors.statusColor(status, hasError: hasError),
            ),
            if (durationMs != null)
              InspectorPill(
                '${durationMs}ms',
                InspectorColors.statusColor(null),
              ),
          ],
        ),
        Text(
          url,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: InspectorTextStyles.caption,
        ),
      ],
    );
  }
}
