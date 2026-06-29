import 'package:flutter/material.dart';

import '../fonts.dart';
import '../session_controller.dart';
import '../theme.dart';
import '../widgets.dart';

class ConfigurationPage extends StatelessWidget {
  const ConfigurationPage({super.key, required this.c});
  final SessionController c;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 720;
    final pad = compact ? 16.0 : 32.0;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(pad, compact ? 18 : 28, pad, 24),
            children: [
              _modelVoice(),
              const SizedBox(height: 24),
              _appearance(),
              const SizedBox(height: 24),
              _connection(),
            ],
          ),
        ),
        _actionBar(context, compact),
      ],
    );
  }

  Widget _modelVoice() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(
            icon: Icons.tune_rounded,
            title: 'AI Model & Voice',
            iconColor: AppColors.cyan,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Flexible(child: SectionLabel('Talk API Token')),
              const SizedBox(width: 8),
              Text(
                'required',
                style: TextStyle(
                  color: AppColors.red.withValues(alpha: 0.9),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _TokenField(controller: c.tokenController),
          const SizedBox(height: 6),
          Text(
            'Sent directly to Talk from this device and stored locally.',
            style: TextStyle(
              color: AppColors.textDim,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _Dropdown(
                  label: 'Voice',
                  value: c.voice,
                  items: SessionController.voices,
                  display: _cap,
                  onChanged: (v) => c.update(() => c.voice = v),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: _Dropdown(
                  label: 'Model',
                  value: c.model,
                  items: SessionController.models,
                  display: (s) => s,
                  onChanged: (v) => c.update(() => c.model = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _Dropdown(
                  label: 'Interface Font',
                  value: c.font.value,
                  items: AppFonts.available,
                  display: (s) => s,
                  onChanged: c.setFont,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: _Dropdown(
                  label: 'Transcribe Model',
                  value: c.transcriptionModel,
                  items: SessionController.transcriptionModels,
                  display: (s) => s,
                  onChanged: (v) => c.update(() => c.transcriptionModel = v),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const SectionLabel('Session Context'),
          const SizedBox(height: 8),
          _Field(
            controller: c.contextController,
            hint:
                'Paste background information or instructions for the AI model here…',
            maxLines: 5,
          ),
        ],
      ),
    );
  }

  Widget _appearance() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(
            icon: Icons.palette_outlined,
            title: 'Appearance',
            iconColor: AppColors.cyan,
          ),
          const SizedBox(height: 20),
          const SectionLabel('Mode'),
          const SizedBox(height: 8),
          _AppearanceModeSelector(
            value: c.appearanceMode,
            onChanged: c.setAppearanceMode,
          ),
          const SizedBox(height: 8),
          Text(
            'Light and dark apply to the bird palettes. The default Talk theme '
            'always stays dark.',
            style: TextStyle(
              color: AppColors.textDim,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 22),
          const SectionLabel('Theme'),
          const SizedBox(height: 12),
          _ThemePicker(selectedId: c.themeId, onSelected: c.setTheme),
        ],
      ),
    );
  }

  Widget _connection() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CardTitle(
            icon: Icons.dns_rounded,
            title: 'Connection',
            iconColor: AppColors.violet,
          ),
          const SizedBox(height: 20),
          const SectionLabel('STUN / TURN server'),
          const SizedBox(height: 8),
          _Field(controller: c.stunTurnController, hint: 'stun:host:port'),
          const SizedBox(height: 6),
          Text(
            'Passed to the WebRTC peer connection. STUN works without '
            'credentials; TURN also needs the username & credential below.',
            style: TextStyle(
              color: AppColors.textDim,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel('TURN Username'),
                    const SizedBox(height: 8),
                    _Field(controller: c.turnUserController, hint: 'optional'),
                  ],
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel('TURN Credential'),
                    const SizedBox(height: 8),
                    _Field(
                      controller: c.turnCredController,
                      hint: 'optional',
                      obscure: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          const SectionLabel('Mic Sensitivity'),
          const SizedBox(height: 8),
          _SensitivitySelector(
            value: c.micSensitivity,
            onChanged: (v) => c.update(() => c.micSensitivity = v),
          ),
          const SizedBox(height: 8),
          Text(
            'Tunes server voice-activity detection. Lower it if the model '
            'replies to background noise or silence; raise it if it misses '
            'soft speech.',
            style: TextStyle(
              color: AppColors.textDim,
              fontSize: 12.5,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, cons) {
              final paramTile = _ParamTile(
                label: 'Max Mic Bitrate',
                value: '${c.maxBitrate} kbps',
                onTap: () => c.update(() {
                  const opts = [32, 48, 64, 96, 128, 192, 256];
                  c.maxBitrate =
                      opts[(opts.indexOf(c.maxBitrate) + 1) % opts.length];
                }),
              );
              // Stack vertically when there isn't room for the fixed-width tile
              // beside the readout, so neither child gets squeezed to overflow.
              if (cons.maxWidth < 460) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    paramTile,
                    const SizedBox(height: 12),
                    _liveReadout(),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 220, child: paramTile),
                  const SizedBox(width: 16),
                  Expanded(child: _liveReadout()),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _liveReadout() {
    final t = c.telemetry;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              color: c.isLive ? AppColors.green : AppColors.textFaint,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              c.isLive
                  ? 'Live · ${t.codecLabel} · ${t.rttMs.round()}ms RTT · ${t.srtpCipher}'
                  : 'Not connected — codec, latency and encryption appear here '
                        'during a live session.',
              style: TextStyle(color: AppColors.textDim, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionBar(BuildContext context, bool compact) {
    final discard = TextButton(
      onPressed: () async {
        await c.reloadConfig();
        if (context.mounted) _snack(context, 'Changes discarded');
      },
      child: Text(
        'Discard Changes',
        style: TextStyle(color: AppColors.textDim, fontSize: 14),
      ),
    );
    final apply = PrimaryButton(
      label: 'Apply Settings',
      icon: Icons.check_rounded,
      onTap: () async {
        await c.saveConfig();
        if (context.mounted) _snack(context, 'Settings applied');
      },
    );
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 16 : 32,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: AppColors.sidebar,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: compact
          ? Row(
              children: [
                Expanded(child: discard),
                const SizedBox(width: 12),
                apply,
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [discard, const SizedBox(width: 16), apply],
            ),
    );
  }

  void _snack(BuildContext context, String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.surfaceAlt,
        behavior: SnackBarBehavior.floating,
        width: 280,
      ),
    );
  }

  static String _cap(String s) =>
      s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}

/// API token field with a show/hide toggle.
class _TokenField extends StatefulWidget {
  const _TokenField({required this.controller});
  final TextEditingController controller;

  @override
  State<_TokenField> createState() => _TokenFieldState();
}

class _TokenFieldState extends State<_TokenField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _obscure,
      cursorColor: AppColors.cyan,
      style: AppFonts.mono(TextStyle(color: AppColors.text, fontSize: 14)),
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surfaceAlt,
        hintText: 'sk-…',
        hintStyle: TextStyle(color: AppColors.textFaint, fontSize: 13.5),
        prefixIcon: Icon(Icons.key_rounded, size: 18, color: AppColors.cyan),
        suffixIcon: IconButton(
          icon: Icon(
            _obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded,
            size: 18,
            color: AppColors.textDim,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.cyan.withValues(alpha: 0.6)),
        ),
      ),
    );
  }
}

class _Dropdown extends StatelessWidget {
  const _Dropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> items;
  final String Function(String) display;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionLabel(label),
        const SizedBox(height: 8),
        DropdownMenu<String>(
          // Recreate when the value changes elsewhere (e.g. Discard Changes) so
          // the field reflects external updates — DropdownMenu otherwise only
          // reads initialSelection once.
          key: ValueKey(value),
          initialSelection: value,
          requestFocusOnTap: false,
          expandedInsets: EdgeInsets.zero,
          trailingIcon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.textDim,
          ),
          selectedTrailingIcon: Icon(
            Icons.keyboard_arrow_up_rounded,
            color: AppColors.textDim,
          ),
          textStyle: TextStyle(
            color: AppColors.text,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: AppColors.surfaceAlt,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: AppColors.cyan.withValues(alpha: 0.6),
              ),
            ),
          ),
          menuStyle: MenuStyle(
            backgroundColor: WidgetStatePropertyAll(AppColors.surfaceAlt),
            surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
            shape: WidgetStatePropertyAll(
              RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: AppColors.border),
              ),
            ),
          ),
          onSelected: (v) {
            if (v != null) onChanged(v);
          },
          dropdownMenuEntries: [
            for (final i in items)
              DropdownMenuEntry<String>(
                value: i,
                label: display(i),
                style: ButtonStyle(
                  foregroundColor: WidgetStatePropertyAll(AppColors.text),
                  textStyle: const WidgetStatePropertyAll(
                    TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    this.maxLines = 1,
    this.obscure = false,
  });
  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final bool obscure;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: obscure ? 1 : maxLines,
      minLines: obscure ? 1 : maxLines,
      obscureText: obscure,
      cursorColor: AppColors.cyan,
      style: TextStyle(color: AppColors.text, fontSize: 14),
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surfaceAlt,
        hintText: hint,
        hintStyle: TextStyle(color: AppColors.textFaint, fontSize: 13.5),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.cyan.withValues(alpha: 0.6)),
        ),
      ),
    );
  }
}

class _ParamTile extends StatelessWidget {
  const _ParamTile({required this.label, required this.value, this.onTap});
  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.label,
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (onTap != null)
                    Icon(
                      Icons.unfold_more_rounded,
                      size: 14,
                      color: AppColors.textFaint,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Material 3 [SegmentedButton] for the VAD sensitivity, themed to the dark
/// dashboard palette (cyan-tinted selection on the inner surface colour).
class _SensitivitySelector extends StatelessWidget {
  const _SensitivitySelector({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    Color fg(Set<WidgetState> s) =>
        s.contains(WidgetState.selected) ? AppColors.cyan : AppColors.textDim;
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<String>(
        showSelectedIcon: false,
        segments: [
          for (final s in SessionController.micSensitivities)
            ButtonSegment<String>(value: s, label: Text(s)),
        ],
        selected: {value},
        onSelectionChanged: (sel) => onChanged(sel.first),
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? AppColors.cyan.withValues(alpha: 0.16)
                : AppColors.surfaceAlt,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(fg),
          overlayColor: WidgetStatePropertyAll(
            AppColors.cyan.withValues(alpha: 0.08),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }
}

/// Light / Dark / System selector, styled to match the other segmented
/// controls on the Configuration page.
class _AppearanceModeSelector extends StatelessWidget {
  const _AppearanceModeSelector({required this.value, required this.onChanged});

  final AppearanceMode value;
  final ValueChanged<AppearanceMode> onChanged;

  @override
  Widget build(BuildContext context) {
    Color fg(Set<WidgetState> s) =>
        s.contains(WidgetState.selected) ? AppColors.cyan : AppColors.textDim;
    return SizedBox(
      width: double.infinity,
      child: SegmentedButton<AppearanceMode>(
        showSelectedIcon: false,
        segments: [
          for (final m in AppearanceMode.values)
            ButtonSegment<AppearanceMode>(value: m, label: Text(m.label)),
        ],
        selected: {value},
        onSelectionChanged: (sel) => onChanged(sel.first),
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected)
                ? AppColors.cyan.withValues(alpha: 0.16)
                : AppColors.surfaceAlt,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(fg),
          overlayColor: WidgetStatePropertyAll(
            AppColors.cyan.withValues(alpha: 0.08),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }
}

/// A responsive grid of theme swatches. Tapping one applies it immediately so
/// the whole dashboard re-skins live.
///
/// Tiles stretch to evenly fill each row: the picker fits as many columns of at
/// least [_minTileWidth] as the available width allows, then divides the
/// remaining space among them. This keeps a single full-width column on phones
/// (instead of stubby fixed-width cards with dead space) and a tidy multi-column
/// grid on wider screens.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.selectedId, required this.onSelected});

  final String selectedId;
  final ValueChanged<String> onSelected;

  static const double _spacing = 12;
  static const double _minTileWidth = 176;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final available = constraints.maxWidth;
        final columns = (available + _spacing) ~/ (_minTileWidth + _spacing);
        final cols = columns < 1 ? 1 : columns;
        final tileWidth = (available - _spacing * (cols - 1)) / cols;

        return Wrap(
          spacing: _spacing,
          runSpacing: _spacing,
          children: [
            for (final theme in AppThemes.all)
              SizedBox(
                width: tileWidth,
                child: _ThemeTile(
                  theme: theme,
                  selected: theme.id == selectedId,
                  onTap: () => onSelected(theme.id),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final AppTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? AppColors.cyan.withValues(alpha: 0.10)
          : AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.cyan : AppColors.border,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  for (final col in theme.swatches) ...[
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: col,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.border, width: 0.5),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  const Spacer(),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: AppColors.cyan,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                theme.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.text,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                theme.description,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textDim, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
