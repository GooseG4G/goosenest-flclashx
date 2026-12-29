import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/features/form/form.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

class ProfileIdentityView extends StatefulWidget {
  final ProfileIdentity identity;

  const ProfileIdentityView({super.key, required this.identity});

  @override
  State<ProfileIdentityView> createState() => _ProfileIdentityViewState();
}

class _ProfileIdentityViewState extends State<ProfileIdentityView> {
  late final _IdentityField _hwid;
  late final _IdentityField _deviceOs;
  late final _IdentityField _osVersion;
  late final _IdentityField _deviceModel;

  @override
  void initState() {
    super.initState();
    final identity = widget.identity;
    _hwid = _IdentityField(identity.hwid);
    _deviceOs = _IdentityField(identity.deviceOs);
    _osVersion = _IdentityField(identity.osVersion);
    _deviceModel = _IdentityField(identity.deviceModel);
    _loadDefaults();
  }

  Future<void> _loadDefaults() async {
    final defaults = await deviceIdentity.headers();
    if (!mounted) return;
    _hwid.setDefault(defaults[hwidHeader]);
    _deviceOs.setDefault(defaults[deviceOsHeader]);
    _osVersion.setDefault(defaults[deviceOsVersionHeader]);
    _deviceModel.setDefault(defaults[deviceModelHeader]);
  }

  @override
  void dispose() {
    _hwid.dispose();
    _deviceOs.dispose();
    _osVersion.dispose();
    _deviceModel.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(
      ProfileIdentity(
        hwid: _hwid.overrideValue,
        deviceOs: _deviceOs.overrideValue,
        osVersion: _osVersion.overrideValue,
        deviceModel: _deviceModel.overrideValue,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final fields = [
      (appLocalizations.profileIdentityHwid, _hwid),
      (appLocalizations.profileIdentityDeviceOs, _deviceOs),
      (appLocalizations.profileIdentityOsVersion, _osVersion),
      (appLocalizations.profileIdentityDeviceModel, _deviceModel),
    ];
    return FocusTraversalGroup(
      policy: PageTraversalPolicy(),
      child: PageFocusScope(
        child: CommonScaffold(
          title: appLocalizations.profileIdentity,
          confirmationAction: IconButtonData(
            glyph: AppGlyphs.check,
            onPressed: _save,
            tooltip: appLocalizations.save,
          ),
          body: Builder(
            builder: (context) => ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16).copyWith(
                top: context.sectionsTopPadding,
                bottom: context.bottomInset + 16,
              ),
              children: [
                generateSection(
                  items: [
                    for (final (title, field) in fields)
                      FormRow(
                        title: title,
                        trailing: FormRowTextField(
                          controller: field.controller,
                          focusNode: field.focusNode,
                          hintText: appLocalizations.optional,
                          autocorrect: false,
                          enableSuggestions: false,
                          inputFormatters: TextInputLimits.deviceHeader(),
                          textInputAction: field == _deviceModel
                              ? TextInputAction.done
                              : TextInputAction.next,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IdentityField {
  final TextEditingController controller;
  final FocusNode focusNode = FocusNode();
  String? _defaultValue;

  _IdentityField(String? value)
    : controller = TextEditingController(text: value) {
    focusNode.addListener(_restoreIfEmpty);
  }

  String? get overrideValue {
    final text = controller.text.trim();
    return text.isEmpty || text == _defaultValue?.trim() ? null : text;
  }

  void setDefault(String? value) {
    _defaultValue = value;
    _restoreIfEmpty();
  }

  void _restoreIfEmpty() {
    if (focusNode.hasFocus || controller.text.trim().isNotEmpty) return;
    controller.text = _defaultValue ?? '';
  }

  void dispose() {
    focusNode.dispose();
    controller.dispose();
  }
}
