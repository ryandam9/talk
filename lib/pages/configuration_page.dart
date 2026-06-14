import 'package:flutter/material.dart';

import '../session_controller.dart';
import '../theme.dart';
import '../widgets.dart';

class ConfigurationPage extends StatelessWidget {
  const ConfigurationPage({super.key, required this.c});
  final SessionController c;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 24),
            children: [
              _modelVoice(),
              const SizedBox(height: 24),
              _network(),
              const SizedBox(height: 24),
              _advanced(),
            ],
          ),
        ),
        _actionBar(context),
      ],
    );
  }

  Widget _modelVoice() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CardTitle(icon: Icons.tune_rounded, title: 'AI Model & Voice'),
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

  Widget _network() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CardTitle(
            icon: Icons.dns_rounded,
            title: 'Network & RTC Servers',
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel('STUN/TURN Endpoint'),
                    const SizedBox(height: 8),
                    _Field(controller: c.stunTurnController, hint: 'turn:…'),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 4,
                child: _Dropdown(
                  label: 'Region',
                  value: c.region,
                  items: SessionController.regions,
                  display: (s) => s,
                  onChanged: (v) => c.update(() => c.region = v),
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                flex: 4,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionLabel('Transport Protocol'),
                    const SizedBox(height: 8),
                    _Segmented(
                      options: const ['UDP', 'TCP'],
                      value: c.transport,
                      onChanged: (v) => c.update(() => c.transport = v),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: c.isLive ? AppColors.green : AppColors.textFaint,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                c.isLive
                    ? 'Latency: ${c.telemetry.rttMs.round()}ms'
                    : 'Latency: not connected',
                style: const TextStyle(color: AppColors.textDim, fontSize: 13),
              ),
              const Spacer(),
              GhostButton(
                label: 'Test Connection',
                icon: Icons.wifi_tethering_rounded,
                onTap: () {},
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _advanced() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const CardTitle(
            icon: Icons.data_object_rounded,
            title: 'Advanced Parameters',
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _ParamTile(
                  label: 'Max Bitrate',
                  value: '${c.maxBitrate} kbps',
                  onTap: () => c.update(() {
                    const opts = [64, 96, 128, 192, 256];
                    c.maxBitrate =
                        opts[(opts.indexOf(c.maxBitrate) + 1) % opts.length];
                  }),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ParamTile(label: 'Audio Codec', value: 'Opus (48kHz)'),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ParamTile(
                  label: 'Buffer Size',
                  value: '${c.bufferFrames} frames',
                  onTap: () => c.update(() {
                    const opts = [512, 1024, 2048, 4096];
                    c.bufferFrames =
                        opts[(opts.indexOf(c.bufferFrames) + 1) % opts.length];
                  }),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ParamTile(
                  label: 'ICE Lite',
                  value: c.iceLite ? 'Enabled' : 'Disabled',
                  valueColor: c.iceLite ? AppColors.green : AppColors.red,
                  onTap: () => c.update(() => c.iceLite = !c.iceLite),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionBar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 18),
      decoration: const BoxDecoration(
        color: AppColors.sidebar,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(
            onPressed: () async {
              await c.reloadConfig();
              if (context.mounted) {
                _snack(context, 'Changes discarded');
              }
            },
            child: const Text(
              'Discard Changes',
              style: TextStyle(color: AppColors.textDim, fontSize: 14),
            ),
          ),
          const SizedBox(width: 16),
          PrimaryButton(
            label: 'Apply Settings',
            icon: Icons.check_rounded,
            onTap: () async {
              await c.saveConfig();
              if (context.mounted) _snack(context, 'Settings applied');
            },
          ),
        ],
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
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              dropdownColor: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.textDim,
              ),
              style: const TextStyle(
                color: AppColors.text,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              items: [
                for (final i in items)
                  DropdownMenuItem(value: i, child: Text(display(i))),
              ],
              onChanged: (v) {
                if (v != null) onChanged(v);
              },
            ),
          ),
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
  });
  final TextEditingController controller;
  final String hint;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      minLines: maxLines,
      cursorColor: AppColors.cyan,
      style: const TextStyle(color: AppColors.text, fontSize: 14),
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.surfaceAlt,
        hintText: hint,
        hintStyle: const TextStyle(color: AppColors.textFaint, fontSize: 13.5),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.cyan.withValues(alpha: 0.6)),
        ),
      ),
    );
  }
}

class _Segmented extends StatelessWidget {
  const _Segmented({
    required this.options,
    required this.value,
    required this.onChanged,
  });
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (final o in options)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(o),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value == o
                        ? AppColors.surfaceHover
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                    border: value == o
                        ? Border.all(color: AppColors.border)
                        : null,
                  ),
                  child: Text(
                    o,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: value == o ? AppColors.text : AppColors.textDim,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ParamTile extends StatelessWidget {
  const _ParamTile({
    required this.label,
    required this.value,
    this.valueColor = AppColors.text,
    this.onTap,
  });
  final String label;
  final String value;
  final Color valueColor;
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: AppText.label),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: valueColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
