// Tarjeta «Servidor MCP» de Ajustes (spec mcp-en-ajustes): interruptor,
// dirección, clave e instrucciones para conectar un agente de IA.

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:store_desk_tools/store_desk_tools.dart' show kMcpPort;

import '../../design_system/desk_layout.dart';
import '../../design_system/store_theme.dart';
import '../../l10n.dart';
import '../../providers.dart';
import 'accounts_page.dart' show AccountHeaderRow;

import 'mcp_server.dart';

const _mask = '••••••••';

/// Orden para Claude Code.
String mcpClaudeCodeCommand(String url, String key) =>
    'claude mcp add --transport http store-desk $url '
    '--header "Authorization: Bearer $key"';

/// Bloque para clientes que aceptan una dirección y cabeceras (Cursor…).
String mcpUrlClientConfig(String url, String key) =>
    const JsonEncoder.withIndent('  ').convert({
      'mcpServers': {
        'store-desk': {
          'url': url,
          'headers': {'Authorization': 'Bearer $key'},
        },
      },
    });

/// Bloque para Claude Desktop, que llega a un servidor local con mcp-remote.
String mcpClaudeDesktopConfig(String url, String key) =>
    const JsonEncoder.withIndent('  ').convert({
      'mcpServers': {
        'store-desk': {
          'command': 'npx',
          'args': [
            '-y',
            'mcp-remote',
            url,
            '--allow-http',
            '--header',
            r'Authorization:${STORE_DESK_AUTH}',
          ],
          'env': {'STORE_DESK_AUTH': 'Bearer $key'},
        },
      },
    });

class McpCard extends ConsumerStatefulWidget {
  const McpCard({super.key});

  @override
  ConsumerState<McpCard> createState() => _McpCardState();
}

class _McpCardState extends ConsumerState<McpCard> {
  bool _showKey = false;

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (mounted) _snack(context.l10n.mcpCopied);
  }

  Future<void> _toggle(bool on) async {
    try {
      await ref.read(mcpServerProvider.notifier).setEnabled(on);
    } catch (_) {
      if (mounted) _snack(context.l10n.mcpSaveFailed);
    }
  }

  Future<void> _newKey() async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l.mcpNewKeyTitle),
        content: Text(l.mcpNewKeyBody),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.mcpNewKey)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(mcpServerProvider.notifier).newKey();
      if (mounted) _snack(l.mcpNewKeyDone);
    } catch (_) {
      if (mounted) _snack(l.mcpKeychainFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final mcp = ref.watch(mcpServerProvider);
    final demo = ref.watch(demoModeProvider);
    final enabled = ref.watch(localDataProvider
        .select((d) => d.valueOrNull?.mcpServerEnabled ?? false));
    final key = mcp.key;
    final shownKey = key == null ? null : (_showKey ? key : _mask);
    final problem = switch (mcp.failure) {
      McpFailure.portBusy => l.mcpPortBusy(mcp.port ?? kMcpPort),
      McpFailure.keychain => l.mcpKeychainFailed,
      McpFailure.other => l.mcpOtherFailed,
      null => null,
    };

    Widget snippet(String title, String full, String shown) => Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: DeskSpace.md, vertical: DeskSpace.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Expanded(child: Text(title, style: theme.textTheme.bodyMedium)),
                TextButton(
                  onPressed: () => _copy(full),
                  child: Text(l.mcpCopy),
                ),
              ]),
              Container(
                padding: const EdgeInsets.all(DeskSpace.sm),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(DeskRadius.md),
                ),
                child: Text(
                  shown,
                  style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'Menlo',
                      fontFamilyFallback: const ['Courier', 'monospace']),
                ),
              ),
            ],
          ),
        );

    return DeskGroup(
      children: [
        AccountHeaderRow(
          icon: Icons.hub_outlined,
          title: l.mcpTitle,
          help: l.mcpHelp,
          connected: mcp.status == McpStatus.listening,
          connectedText: l.mcpOn,
          disconnectedText: l.mcpOff,
        ),
        DeskRow(
          title: l.mcpSwitch,
          subtitle: demo ? l.mcpDemo : l.mcpOnlyOpen,
          trailing: Switch(
            value: enabled,
            onChanged: demo ? null : _toggle,
          ),
        ),
        if (enabled && !demo) ...[
          if (mcp.status == McpStatus.starting) DeskRow(title: l.mcpStarting),
          if (problem != null)
            DeskRow(
              title: problem,
              titleStyle: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.error),
              trailing: TextButton(
                onPressed: () => ref.read(mcpServerProvider.notifier).retry(),
                child: Text(l.mcpRetry),
              ),
            ),
          if (key != null) ...[
            DeskRow(
              title: l.mcpAddress,
              subtitle: mcp.url,
              trailing: TextButton(
                onPressed: () => _copy(mcp.url),
                child: Text(l.mcpCopy),
              ),
            ),
            DeskRow(
              title: l.mcpKey,
              subtitle: shownKey,
              trailing: Wrap(spacing: DeskSpace.xs, children: [
                TextButton(
                  onPressed: () => setState(() => _showKey = !_showKey),
                  child: Text(_showKey ? l.mcpHideKey : l.mcpShowKey),
                ),
                TextButton(
                  onPressed: () => _copy(key),
                  child: Text(l.mcpCopy),
                ),
                TextButton(
                  onPressed: _newKey,
                  child: Text(l.mcpNewKey),
                ),
              ]),
            ),
            DeskRow(title: l.mcpConnectTitle, subtitle: l.mcpConnectHelp),
            snippet(
              l.mcpClaudeCode,
              mcpClaudeCodeCommand(mcp.url, key),
              mcpClaudeCodeCommand(mcp.url, shownKey!),
            ),
            snippet(
              l.mcpUrlClients,
              mcpUrlClientConfig(mcp.url, key),
              mcpUrlClientConfig(mcp.url, shownKey),
            ),
            snippet(
              l.mcpClaudeDesktop,
              mcpClaudeDesktopConfig(mcp.url, key),
              mcpClaudeDesktopConfig(mcp.url, shownKey),
            ),
          ],
        ],
      ],
    );
  }
}
