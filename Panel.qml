pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Window
import Quickshell.Io
import qs.Commons as C
import qs.Ui as Ui
import "Model.js" as Model

Ui.Panel {
  id: root
  moduleName: "io.github.filipechagas.choosium"
  manageIpc: false

  property var anchorItem: null
  property var host: null
  property var service: null

  property string page: "dashboard"
  property var rules: []
  property string fallbackBrowser: ""
  property string fallbackProfile: ""
  property bool busy: false
  property string pendingRequestId: ""
  property string pendingAction: ""
  property string refreshRequestId: ""
  property int requestSerial: 0
  property string statusText: ""
  property string statusKind: "info"

  property int editingIndex: -1
  property string editorRevision: ""
  property string editorName: ""
  property string editorBrowser: ""
  property string editorProfile: ""
  property var editorClients: []
  property var editorDomains: []
  property string editorClientDraft: ""
  property string editorDomainDraft: ""
  property string pendingEditorFocus: ""
  property int deleteIndex: -1

  readonly property var panelView: popup.loadedContent
  readonly property var editorView: panelView ? panelView.editorItem : null

  readonly property string instanceKey: Date.now().toString(36)
    + "-" + Math.floor(Math.random() * 0x1000000).toString(36)
  readonly property color foreground: C.Color.popups.text
  readonly property color muted: C.Color.muted
  readonly property color accent: C.Color.accent
  readonly property color urgent: C.Color.urgent
  readonly property string fontFamily: bar ? bar.fontFamily : C.Style.font.family
  readonly property var browsers: service ? service.browsers : []
  readonly property string helperPath: service ? String(service.helperPath || "") : ""
  readonly property bool serviceReady: service ? !!service.ready : false
  readonly property bool routingHealthy: serviceReady
    && service && service.isDefault && service.desktopInstalled
  readonly property bool handlerNeedsRepair: serviceReady
    && service && (service.handlerNeedsRepair || (service.isDefault && !service.desktopInstalled))

  function nextRequestId(kind) {
    requestSerial++
    return "panel:" + instanceKey + ":" + kind + ":" + requestSerial
  }

  function setStatus(message, kind) {
    statusText = String(message || "")
    statusKind = String(kind || "info")
    if (statusText !== "" && opened)
      Qt.callLater(function() {
        if (root.panelView && root.panelView.statusSurface)
          root.reveal(root.panelView.statusSurface)
      })
  }

  function resetScroll() {
    if (panelView && panelView.panelScroll) panelView.panelScroll.contentY = 0
  }

  function reveal(item) {
    var scroll = panelView ? panelView.panelScroll : null
    var column = panelView ? panelView.contentColumn : null
    if (!item || !scroll || !column || scroll.height <= 0) return
    var point = item.mapToItem(column, 0, 0)
    var top = point.y
    var bottom = top + item.height
    if (top < scroll.contentY)
      scroll.contentY = Math.max(0, top)
    else if (bottom > scroll.contentY + scroll.height)
      scroll.contentY = Math.min(
        Math.max(0, scroll.contentHeight - scroll.height),
        bottom - scroll.height)
  }

  function syncFromService() {
    if (!service || !service.config) return
    fallbackBrowser = String(service.config.default && service.config.default.browser || "")
    fallbackProfile = String(service.config.default && service.config.default.profile || "")
    rules = Model.cloneRules(service.config.rules)
  }

  function refresh() {
    if (!service || service.hasOperation("status")) return
    refreshRequestId = nextRequestId("status")
    service.request("status", {}, refreshRequestId, 100)
  }

  function requestOperation(operation, payload, action) {
    if (!service || busy) return ""
    busy = true
    pendingAction = String(action || operation)
    pendingRequestId = nextRequestId(operation)
    service.request(operation, payload || {}, pendingRequestId, 120)
    return pendingRequestId
  }

  function persist(nextFallback, nextRules, action, expectedRevision) {
    var revision = expectedRevision === undefined
      ? (service ? String(service.revision || "") : "")
      : String(expectedRevision)
    var defaults = { browser: String(nextFallback || "") }
    if (fallbackProfile) defaults.profile = fallbackProfile
    return requestOperation("save", {
      config: {
        default: defaults,
        rules: Model.cloneRules(nextRules)
      },
      expectedRevision: revision
    }, action)
  }

  function changeFallback(value) {
    var selected = String(value || "")
    if (!selected || selected === fallbackBrowser || busy) return
    fallbackBrowser = selected
    // A profile belongs to the browser it was chosen for.
    fallbackProfile = ""
    persist(selected, rules, "fallback")
  }

  function changeFallbackProfile(value) {
    var selected = String(value || "")
    if (selected === fallbackProfile || busy) return
    fallbackProfile = selected
    persist(fallbackBrowser, rules, "fallback")
  }

  function changeEditorBrowser(value) {
    var selected = String(value || "")
    if (selected === editorBrowser) return
    editorBrowser = selected
    editorProfile = ""
  }

  function focusRuleName() {
    pendingEditorFocus = "ruleName"
    Qt.callLater(function() {
      if (root.page === "editor" && root.editorView && root.editorView.ruleNameField) {
        root.pendingEditorFocus = ""
        root.editorView.ruleNameField.forceActiveFocus()
      }
    })
  }

  function beginAdd() {
    editingIndex = -1
    editorRevision = service ? String(service.revision || "") : ""
    editorName = ""
    editorBrowser = fallbackBrowser
    editorProfile = fallbackProfile
    editorClients = []
    editorDomains = []
    editorClientDraft = ""
    editorDomainDraft = ""
    setStatus("")
    page = "editor"
    resetScroll()
    focusRuleName()
  }

  function beginEdit(index) {
    if (index < 0 || index >= rules.length) return
    var rule = rules[index]
    editingIndex = index
    editorRevision = service ? String(service.revision || "") : ""
    editorName = String(rule.name || "")
    editorBrowser = String(rule.browser || fallbackBrowser)
    editorProfile = String(rule.browser ? rule.profile || "" : fallbackProfile)
    editorClients = Model.uniqueStrings(rule.clients)
    editorDomains = Model.uniqueStrings(rule.url)
    editorClientDraft = ""
    editorDomainDraft = ""
    setStatus("")
    page = "editor"
    resetScroll()
    focusRuleName()
  }

  function leaveEditor() {
    pendingEditorFocus = ""
    editorClientDraft = ""
    editorDomainDraft = ""
    page = "dashboard"
    setStatus("")
    resetScroll()
  }

  function addManualClient() {
    var field = editorView ? editorView.clientField : null
    var raw = field ? field.text : editorClientDraft
    var value = String(raw || "").trim()
    if (!value) return
    editorClients = Model.addUnique(editorClients, value)
    if (!editorName) editorName = Model.titleFromClient(value)
    editorClientDraft = ""
    if (field) field.text = ""
  }

  function addDomain() {
    var field = editorView ? editorView.domainField : null
    var raw = field ? field.text : editorDomainDraft
    var value = Model.cleanDomain(raw)
    if (!value) {
      setStatus("Enter a website such as github.com.", "error")
      if (field) field.forceActiveFocus()
      return
    }
    editorDomains = Model.addUnique(editorDomains, value)
    editorDomainDraft = ""
    if (field) field.text = ""
    setStatus("")
  }

  function saveEditor() {
    if (!service || String(service.revision || "") !== editorRevision) {
      setStatus("Routes changed in another panel. Go back and reopen this route before saving.", "error")
      return
    }
    var candidate = {
      name: editorName,
      browser: editorBrowser,
      profile: editorProfile,
      clients: editorClients,
      url: editorDomains
    }
    var error = Model.ruleError(candidate, rules, editingIndex)
    if (error) {
      setStatus(error, "error")
      return
    }
    var next = Model.upsertRule(rules, editingIndex, candidate)
    persist(fallbackBrowser, next, "rule", editorRevision)
  }

  function moveRule(index, direction) {
    if (busy) return
    persist(fallbackBrowser, Model.moveRule(rules, index, direction), "move")
  }

  function askDelete(index) {
    if (busy || index < 0 || index >= rules.length) return
    deleteIndex = index
    var view = popup.ensureContent()
    if (!view || !view.deleteDialog) return
    view.deleteDialog.message = "Delete the route '" + String(rules[index].name || "") + "'?"
    view.deleteDialog.opened = true
    view.forceActiveFocus()
  }

  function confirmDelete() {
    if (panelView && panelView.deleteDialog) panelView.deleteDialog.opened = false
    if (deleteIndex < 0) return
    persist(fallbackBrowser, Model.removeRule(rules, deleteIndex), "delete")
    deleteIndex = -1
  }

  function makeDefault() {
    requestOperation("set-default", {}, "set-default")
  }

  function open() {
    controller.show()
    syncFromService()
    refresh()
  }

  function close() {
    if (panelView && panelView.deleteDialog) panelView.deleteDialog.opened = false
    controller.hide()
  }

  function toggle() {
    if (opened) close()
    else open()
  }

  function handleResponse(requestId, operation, result) {
    if (requestId === refreshRequestId) {
      refreshRequestId = ""
      if (result && result.ok) syncFromService()
      else setStatus(String(result && result.error || "Could not refresh Choosium."), "error")
      return
    }
    if (requestId !== pendingRequestId) return

    busy = false
    pendingRequestId = ""
    if (!result || !result.ok) {
      syncFromService()
      setStatus(String(result && result.error || "The change could not be saved."), "error")
      return
    }

    syncFromService()
    if (pendingAction === "rule") {
      page = "dashboard"
      resetScroll()
    }
    var fallbackMessage = pendingAction === "fallback" ? "Default destination saved."
      : pendingAction === "move" ? "Route order saved."
      : pendingAction === "delete" ? "Route deleted."
      : pendingAction === "rule" ? "Route saved."
      : String(result.message || "Saved.")
    setStatus(fallbackMessage, "success")
    pendingAction = ""
  }

  onOpenedChanged: {
    if (opened) {
      syncFromService()
      refresh()
    }
  }

  onServiceChanged: {
    syncFromService()
    if (opened) refresh()
  }

  onEditorNameChanged: {
    var field = editorView ? editorView.ruleNameField : null
    if (field && field.text !== editorName)
      field.text = editorName
  }

  onEditorClientsChanged: {
    var picker = editorView ? editorView.clientPicker : null
    if (!picker) return
    var current = JSON.stringify(picker.values || [])
    var next = JSON.stringify(editorClients || [])
    if (current !== next) picker.values = Model.uniqueStrings(editorClients)
  }

  Connections {
    target: root.service
    function onResponse(requestId, operation, result) {
      root.handleResponse(requestId, operation, result)
    }
    function onConfigChanged() {
      if (!root.busy && root.page === "dashboard") root.syncFromService()
    }
    function onReadyChanged() {
      if (root.service && root.service.ready && !root.busy && root.page === "dashboard")
        root.syncFromService()
    }
  }

  Ui.KeyboardPanel {
    id: popup
    anchorItem: root.anchorItem
    owner: root.host || root
    bar: root.bar
    open: root.opened
    centerOnBar: true
    focusTarget: popup.loadedContent
    contentWidth: popup.fittedContentWidth(C.Style.space(620))
    contentHeight: popup.fittedContentHeight(popup.loadedContentHeight, C.Style.space(760))

    content: FocusScope {
      id: panelFocus
      anchors.fill: parent
      focus: true

      property real lastOpenHeight: C.Style.space(320)
      implicitHeight: root.opened ? contentColumn.implicitHeight : lastOpenHeight

      readonly property alias panelScroll: panelScroll
      readonly property alias contentColumn: contentColumn
      readonly property alias statusSurface: statusSurface
      readonly property alias deleteDialog: deleteDialog
      readonly property var editorItem: editorLoader.item

      Keys.priority: deleteDialog.opened ? Keys.BeforeItem : Keys.AfterItem
      Keys.onPressed: function(event) {
        if (deleteDialog.opened && deleteDialog.handleKey(event)) {
          event.accepted = true
        } else if (event.key === Qt.Key_Escape) {
          if (root.page === "editor") root.leaveEditor()
          else root.close()
          event.accepted = true
        }
      }

      Flickable {
        id: panelScroll
        anchors.fill: parent
        contentWidth: width
        contentHeight: contentColumn.implicitHeight
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height
        clip: true

        QQC.ScrollBar.vertical: QQC.ScrollBar {
          policy: QQC.ScrollBar.AsNeeded
        }

        Column {
          id: contentColumn
          width: panelScroll.width
          spacing: C.Style.spacing.panelGap
          onImplicitHeightChanged: {
            if (root.opened && implicitHeight > 0) panelFocus.lastOpenHeight = implicitHeight
          }

          Row {
            id: headerRow
            width: parent.width
            spacing: C.Style.space(12)

            Ui.BorderSurface {
              id: brandMark
              width: C.Style.space(52)
              height: width
              radius: C.Style.cornerRadius
              color: C.Style.selectedFillFor(root.foreground, root.accent)
              borderSpec: C.Border.controlSpec("selected", root.foreground, root.accent)

              Text {
                anchors.centerIn: parent
                text: "󰖟"
                color: root.accent
                font.family: root.fontFamily
                font.pixelSize: C.Style.font.display
              }
            }

            Column {
              width: headerRow.width - brandMark.width - defaultBadge.width - headerRow.spacing * 2
              anchors.verticalCenter: brandMark.verticalCenter
              spacing: C.Style.spacing.xs

              Text {
                width: parent.width
                text: "CHOOSIUM"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: C.Style.font.heading
                font.bold: true
                font.letterSpacing: 1.4
                elide: Text.ElideRight
              }

              Text {
                width: parent.width
                text: "Every link, in the right browser."
                color: root.muted
                font.family: root.fontFamily
                font.pixelSize: C.Style.font.bodySmall
                elide: Text.ElideRight
              }
            }

            Ui.BorderSurface {
              id: defaultBadge
              width: defaultBadgeText.implicitWidth + C.Style.space(16)
              height: defaultBadgeText.implicitHeight + C.Style.space(10)
              anchors.verticalCenter: brandMark.verticalCenter
              radius: C.Style.cornerRadius
              color: root.routingHealthy
                ? C.Style.selectedFillFor(root.foreground, root.accent)
                : (root.handlerNeedsRepair
                  ? C.Style.normalFillFor(root.urgent, root.urgent)
                  : C.Style.normalFillFor(root.foreground, root.accent))
              borderSpec: C.Border.controlSpec(
                root.routingHealthy ? "selected" : "normal",
                root.handlerNeedsRepair ? root.urgent : root.foreground,
                root.handlerNeedsRepair ? root.urgent : root.accent)

              Text {
                id: defaultBadgeText
                anchors.centerIn: parent
                text: root.routingHealthy ? "ROUTING"
                  : (root.handlerNeedsRepair ? "REPAIR" : "STANDBY")
                color: root.routingHealthy ? root.accent
                  : (root.handlerNeedsRepair ? root.urgent : root.muted)
                font.family: root.fontFamily
                font.pixelSize: C.Style.font.caption
                font.bold: true
                font.letterSpacing: 0.8
              }
            }
          }

          Ui.PanelSeparator {
            width: parent.width
            foreground: root.foreground
          }

          Column {
            id: dashboard
            visible: root.page === "dashboard"
            width: parent.width
            spacing: C.Style.spacing.panelGap

            Ui.BorderSurface {
              visible: !root.serviceReady
              width: parent.width
              height: serviceStateText.implicitHeight + C.Style.space(20)
              radius: C.Style.cornerRadius
              color: root.service && root.service.initializationError !== ""
                ? C.Style.normalFillFor(root.urgent, root.urgent)
                : C.Style.normalFillFor(root.foreground, root.accent)
              borderSpec: C.Border.controlSpec(
                root.service && root.service.initializationError !== "" ? "hover-cursor" : "normal",
                root.service && root.service.initializationError !== "" ? root.urgent : root.foreground,
                root.service && root.service.initializationError !== "" ? root.urgent : root.accent)

              Text {
                id: serviceStateText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: C.Style.space(10)
                anchors.rightMargin: C.Style.space(10)
                text: root.service && root.service.initializationError !== ""
                  ? root.service.initializationError
                  : "Loading browsers and routing configuration..."
                color: root.service && root.service.initializationError !== ""
                  ? root.urgent : root.muted
                font.family: root.fontFamily
                font.pixelSize: C.Style.font.bodySmall
                wrapMode: Text.WordWrap
              }
            }

            Ui.BorderSurface {
              width: parent.width
              height: systemColumn.implicitHeight + C.Style.space(28)
              radius: C.Style.cornerRadius
              color: C.Style.normalFillFor(root.foreground, root.accent)
              borderSpec: C.Border.controlSpec("normal", root.foreground, root.accent)

              Column {
                id: systemColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: C.Style.space(14)
                anchors.rightMargin: C.Style.space(14)
                spacing: C.Style.space(10)

                Grid {
                  id: systemHeading
                  width: parent.width
                  height: childrenRect.height
                  columns: width >= C.Style.space(340) ? 2 : 1
                  columnSpacing: C.Style.space(10)
                  rowSpacing: C.Style.space(4)

                  Text {
                    id: systemTitle
                    width: systemHeading.columns === 2
                      ? systemHeading.width * 0.55 - systemHeading.columnSpacing
                      : systemHeading.width
                    text: "DEFAULT BROWSER"
                    color: root.foreground
                    font.family: root.fontFamily
                    font.pixelSize: C.Style.font.subtitle
                    font.bold: true
                    font.letterSpacing: 0.8
                  }

                  Text {
                    id: systemState
                    width: systemHeading.columns === 2
                      ? systemHeading.width * 0.45
                      : systemHeading.width
                    text: root.routingHealthy ? "CHOOSIUM"
                      : (root.handlerNeedsRepair ? "CHOOSIUM NEEDS REPAIR"
                      : String(root.service && root.service.currentDefaultName || "NOT SET").toUpperCase()
                      )
                    textFormat: Text.PlainText
                    color: root.routingHealthy ? root.accent
                      : (root.handlerNeedsRepair ? root.urgent : root.muted)
                    font.family: root.fontFamily
                    font.pixelSize: C.Style.font.caption
                    font.bold: true
                    font.letterSpacing: 0.7
                    horizontalAlignment: systemHeading.columns === 2 ? Text.AlignRight : Text.AlignLeft
                    elide: Text.ElideRight
                  }
                }

                Text {
                  width: parent.width
                  text: root.routingHealthy
                    ? "Choosium is your default browser. It checks the routes below, then sends unmatched links to your default destination."
                    : (root.handlerNeedsRepair
                      ? "Choosium needs to be set as your default browser again."
                      : String(root.service && root.service.currentDefaultName || "Another browser") + " is currently your default browser.")
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: C.Style.font.bodySmall
                  wrapMode: Text.WordWrap
                }

                BrowserChoices {
                  width: parent.width
                  enabled: !root.busy && root.browsers.length > 0
                  label: "NO MATCHES GO TO"
                  value: root.fallbackBrowser
                  options: root.browsers
                  onChanged: function(value) { root.changeFallback(value) }
                }

                BrowserChoices {
                  readonly property var profileChoices:
                    Model.profileOptions(root.fallbackBrowser, root.fallbackProfile, root.browsers)
                  visible: profileChoices.length > 0
                  width: parent.width
                  enabled: !root.busy
                  label: "PROFILE"
                  value: root.fallbackProfile
                  options: profileChoices
                  onChanged: function(value) { root.changeFallbackProfile(value) }
                }

                Flow {
                  width: parent.width
                  height: childrenRect.height
                  spacing: C.Style.spacing.rowGap

                  Ui.Button {
                    visible: root.serviceReady && !root.routingHealthy
                    text: root.busy ? "Working..."
                      : "Set Choosium as your Default browser"
                    iconText: root.busy ? "\uf110" : "\uf0c1"
                    iconSpinning: root.busy
                    bordered: true
                    selected: true
                    focusable: true
                    enabled: !root.busy && root.fallbackBrowser !== ""
                    opacity: enabled ? 1 : 0.45
                    foreground: root.foreground
                    fontFamily: root.fontFamily
                    onClicked: root.makeDefault()
                  }

                  Ui.Button {
                    text: "Refresh"
                    iconText: "\uf2f1"
                    bordered: true
                    focusable: true
                    enabled: !root.busy
                    opacity: enabled ? 1 : 0.45
                    foreground: root.foreground
                    fontFamily: root.fontFamily
                    onClicked: root.refresh()
                  }
                }
              }
            }

            Ui.BorderSurface {
              visible: root.service && root.service.legacyConfig
              width: parent.width
              height: migrationText.implicitHeight + C.Style.space(20)
              radius: C.Style.cornerRadius
              color: C.Style.selectedFillFor(root.foreground, root.accent)
              borderSpec: C.Border.controlSpec("selected", root.foreground, root.accent)

              Text {
                id: migrationText
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: C.Style.space(10)
                anchors.rightMargin: C.Style.space(10)
                text: "Hyprchoosy config detected. Your existing routes are loaded and will move to Choosium when you save or make it the default."
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: C.Style.font.bodySmall
                wrapMode: Text.WordWrap
              }
            }

            Item {
              width: parent.width
              height: Math.max(routesTitle.implicitHeight, addRouteButton.implicitHeight)

              Text {
                id: routesTitle
                anchors.left: parent.left
                anchors.right: addRouteButton.left
                anchors.rightMargin: C.Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                text: "ROUTES"
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: C.Style.font.subtitle
                font.bold: true
                font.letterSpacing: 0.8
                elide: Text.ElideRight
              }

              Ui.Button {
                id: addRouteButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "Add route"
                iconText: "+"
                bordered: true
                selected: true
                focusable: true
                enabled: !root.busy && root.browsers.length > 0
                opacity: enabled ? 1 : 0.45
                foreground: root.foreground
                fontFamily: root.fontFamily
                onClicked: root.beginAdd()
              }
            }

            Text {
              width: parent.width
              text: "App routes win over website routes. Earlier matches win."
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: C.Style.font.caption
              wrapMode: Text.WordWrap
            }

            Ui.BorderSurface {
              visible: root.rules.length === 0
              width: parent.width
              height: emptyColumn.implicitHeight + C.Style.space(36)
              radius: C.Style.cornerRadius
              color: "transparent"
              borderSpec: C.Border.controlSpec("normal", root.foreground, root.accent)

              Column {
                id: emptyColumn
                anchors.centerIn: parent
                width: parent.width - C.Style.space(48)
                spacing: C.Style.space(8)

                Text {
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: "\uf074"
                  color: root.accent
                  font.family: root.fontFamily
                  font.pixelSize: C.Style.font.display
                }

                Text {
                  width: parent.width
                  text: "No routes yet"
                  horizontalAlignment: Text.AlignHCenter
                  color: root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: C.Style.font.subtitle
                  font.bold: true
                }

                Text {
                  width: parent.width
                  text: "Add one and pick from the apps that are open right now."
                  horizontalAlignment: Text.AlignHCenter
                  color: root.muted
                  font.family: root.fontFamily
                  font.pixelSize: C.Style.font.bodySmall
                  wrapMode: Text.WordWrap
                }
              }
            }

            Repeater {
              model: root.rules

              delegate: RuleCard {
                required property var modelData
                required property int index
                rule: modelData
                ruleIndex: index
              }
            }

            Text {
              visible: root.serviceReady
              width: parent.width
              text: "Config: " + String(root.service && root.service.sourcePath || "")
              textFormat: Text.PlainText
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: C.Style.font.caption
              elide: Text.ElideMiddle
            }
          }

          Loader {
            id: editorLoader
            active: root.opened && root.page === "editor"
            visible: active
            width: parent.width
            sourceComponent: editorComponent
            onLoaded: {
              if (root.pendingEditorFocus === "ruleName" && item && item.ruleNameField) {
                root.pendingEditorFocus = ""
                Qt.callLater(function() {
                  if (editorLoader.item && editorLoader.item.ruleNameField)
                    editorLoader.item.ruleNameField.forceActiveFocus()
                })
              }
            }
          }

          Ui.BorderSurface {
            id: statusSurface
            visible: root.statusText !== ""
            width: parent.width
            height: statusLabel.implicitHeight + C.Style.space(20)
            radius: C.Style.cornerRadius
            color: root.statusKind === "error"
              ? C.Style.normalFillFor(root.urgent, root.urgent)
              : C.Style.normalFillFor(root.foreground, root.accent)
            borderSpec: C.Border.controlSpec(
              root.statusKind === "error" ? "hover-cursor" : "normal",
              root.statusKind === "error" ? root.urgent : root.foreground,
              root.statusKind === "error" ? root.urgent : root.accent)

            Text {
              id: statusLabel
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: C.Style.space(10)
              anchors.rightMargin: C.Style.space(10)
              text: (root.statusKind === "error" ? "!  " : ">  ") + root.statusText
              textFormat: Text.PlainText
              color: root.statusKind === "error" ? root.urgent : root.foreground
              font.family: root.fontFamily
              font.pixelSize: C.Style.font.bodySmall
              wrapMode: Text.WordWrap
            }
          }

          Item {
            width: 1
            height: C.Style.spacing.hairline
          }
        }
      }

      Ui.ConfirmDialog {
        id: deleteDialog
        anchors.fill: parent
        z: 20
        confirmText: "Delete"
        cancelText: "Cancel"
        foreground: root.foreground
        selectedText: root.accent
        fontFamily: root.fontFamily
        onCanceled: {
          opened = false
          root.deleteIndex = -1
        }
        onConfirmed: root.confirmDelete()
      }
    }
  }

  Component {
    id: editorComponent

    Column {
      id: editor
      width: parent ? parent.width : 0
      spacing: C.Style.spacing.panelGap

      readonly property alias ruleNameField: ruleNameField
      readonly property alias clientPicker: clientPicker
      readonly property alias clientField: clientField
      readonly property alias domainField: domainField

      Item {
        width: parent.width
        height: Math.max(backButton.implicitHeight, editorHeading.implicitHeight)

        Ui.Button {
          id: backButton
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          text: "Back"
          iconText: "\uf060"
          bordered: true
          focusable: true
          enabled: !root.busy
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: root.leaveEditor()
        }

        Column {
          id: editorHeading
          anchors.left: backButton.right
          anchors.leftMargin: C.Style.space(14)
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: C.Style.spacing.xs

          Text {
            width: parent.width
            text: root.editingIndex < 0 ? "NEW ROUTE" : "EDIT ROUTE"
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: C.Style.font.subtitle
            font.bold: true
            font.letterSpacing: 0.9
          }

          Text {
            width: parent.width
            text: "Choose what should match, then where its links should open."
            color: root.muted
            font.family: root.fontFamily
            font.pixelSize: C.Style.font.caption
            elide: Text.ElideRight
          }
        }
      }

      Column {
        width: parent.width
        spacing: C.Style.space(8)

        Text {
          text: "ROUTE NAME"
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: C.Style.font.caption
          font.bold: true
          font.letterSpacing: 0.8
        }

        RouteTextField {
          id: ruleNameField
          width: parent.width
          enabled: !root.busy
          text: root.editorName
          placeholderText: "Work links"
          maximumLength: 80
          foreground: root.foreground
          accent: root.accent
          fontFamily: root.fontFamily
          helperPath: root.helperPath
          onTextEdited: root.editorName = text
          onActiveFocusChanged: if (activeFocus) root.reveal(this)
        }
      }

      BrowserChoices {
        width: parent.width
        enabled: !root.busy
        label: "OPEN IN"
        value: root.editorBrowser
        options: root.browsers
        onChanged: function(value) { root.changeEditorBrowser(value) }
      }

      BrowserChoices {
        readonly property var profileChoices:
          Model.profileOptions(root.editorBrowser, root.editorProfile, root.browsers)
        visible: profileChoices.length > 0
        width: parent.width
        enabled: !root.busy
        label: "PROFILE"
        value: root.editorProfile
        options: profileChoices
        onChanged: function(value) { root.editorProfile = value }
      }

      Ui.PanelSeparator {
        width: parent.width
        foreground: root.foreground
      }

      Column {
        width: parent.width
        spacing: C.Style.space(8)

        Text {
          text: "SOURCE APPS"
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: C.Style.font.subtitle
          font.bold: true
          font.letterSpacing: 0.8
        }

        Text {
          width: parent.width
          text: "Open the picker to see windows reported by hyprctl right now. Select one or several app classes."
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: C.Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        ClientPicker {
          id: clientPicker
          width: parent.width
          enabled: !root.busy
          values: root.editorClients
          options: Model.optionsForValues(root.editorClients)
          optionsCommand: root.helperPath !== ""
            ? ["python3", root.helperPath, "client-options"]
            : []
          optionsCommandCwd: root.service ? root.service.pluginDir : ""
          helperPath: root.helperPath
          placeholderText: "Search open apps..."
          emptyText: "No open Hyprland clients found"
          noSelectionText: "Choose from open apps"
          triggerLabel: "Choose from open apps"
          foreground: root.foreground
          accent: root.accent
          fontFamily: root.fontFamily
          onChanged: function(values) {
            root.editorClients = values
            if (!root.editorName && values.length > 0)
              root.editorName = Model.titleFromClient(values[0])
          }
        }

        Grid {
          id: clientEntryGrid
          width: parent.width
          height: childrenRect.height
          columns: width >= C.Style.space(360) ? 2 : 1
          columnSpacing: C.Style.spacing.rowGap
          rowSpacing: C.Style.spacing.rowGap

          RouteTextField {
            id: clientField
            width: clientEntryGrid.columns === 2
              ? clientEntryGrid.width - addClientButton.implicitWidth - clientEntryGrid.columnSpacing
              : clientEntryGrid.width
            enabled: !root.busy
            text: root.editorClientDraft
            placeholderText: "Or type an app class, e.g. slack"
            maximumLength: 255
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            helperPath: root.helperPath
            onTextEdited: root.editorClientDraft = text
            onAccepted: root.addManualClient()
            onActiveFocusChanged: if (activeFocus) root.reveal(this)
          }

          Ui.Button {
            id: addClientButton
            width: clientEntryGrid.columns === 2 ? implicitWidth : clientEntryGrid.width
            text: "Add app"
            bordered: true
            focusable: true
            enabled: !root.busy && clientField.text.trim() !== ""
            opacity: enabled ? 1 : 0.45
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: root.addManualClient()
          }
        }

        Flow {
          visible: root.editorClients.length > 0
          width: parent.width
          height: childrenRect.height
          spacing: C.Style.spacing.md

          Repeater {
            model: root.editorClients

            Ui.Button {
              required property string modelData
              text: "x  " + Model.plainText(modelData)
              tooltipText: "Remove " + modelData
              bordered: true
              focusable: true
              enabled: !root.busy
              horizontalPadding: C.Style.space(8)
              verticalPadding: C.Style.space(4)
              foreground: root.foreground
              fontFamily: root.fontFamily
              onClicked: root.editorClients = Model.removeValue(root.editorClients, modelData)
            }
          }
        }
      }

      Ui.PanelSeparator {
        width: parent.width
        foreground: root.foreground
      }

      Column {
        width: parent.width
        spacing: C.Style.space(8)

        Text {
          text: "WEBSITES (OPTIONAL)"
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: C.Style.font.subtitle
          font.bold: true
          font.letterSpacing: 0.8
        }

        Text {
          width: parent.width
          text: "A domain also matches all of its subdomains. App matches still take priority."
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: C.Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        Grid {
          id: domainEntryGrid
          width: parent.width
          height: childrenRect.height
          columns: width >= C.Style.space(360) ? 2 : 1
          columnSpacing: C.Style.spacing.rowGap
          rowSpacing: C.Style.spacing.rowGap

          RouteTextField {
            id: domainField
            width: domainEntryGrid.columns === 2
              ? domainEntryGrid.width - addDomainButton.implicitWidth - domainEntryGrid.columnSpacing
              : domainEntryGrid.width
            enabled: !root.busy
            text: root.editorDomainDraft
            placeholderText: "github.com"
            maximumLength: 2048
            foreground: root.foreground
            accent: root.accent
            fontFamily: root.fontFamily
            helperPath: root.helperPath
            inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoPredictiveText
            onTextEdited: root.editorDomainDraft = text
            onAccepted: root.addDomain()
            onActiveFocusChanged: if (activeFocus) root.reveal(this)
          }

          Ui.Button {
            id: addDomainButton
            width: domainEntryGrid.columns === 2 ? implicitWidth : domainEntryGrid.width
            text: "Add site"
            bordered: true
            focusable: true
            enabled: !root.busy && domainField.text.trim() !== ""
            opacity: enabled ? 1 : 0.45
            foreground: root.foreground
            fontFamily: root.fontFamily
            onClicked: root.addDomain()
          }
        }

        Flow {
          visible: root.editorDomains.length > 0
          width: parent.width
          height: childrenRect.height
          spacing: C.Style.spacing.md

          Repeater {
            model: root.editorDomains

            Ui.Button {
              required property string modelData
              text: "x  " + Model.plainText(modelData)
              tooltipText: "Remove " + modelData
              bordered: true
              focusable: true
              enabled: !root.busy
              horizontalPadding: C.Style.space(8)
              verticalPadding: C.Style.space(4)
              foreground: root.foreground
              fontFamily: root.fontFamily
              onClicked: root.editorDomains = Model.removeValue(root.editorDomains, modelData)
            }
          }
        }
      }

      Flow {
        width: parent.width
        height: childrenRect.height
        spacing: C.Style.spacing.rowGap

        Ui.Button {
          text: root.busy ? "Saving..." : "Save route"
          iconText: root.busy ? "\uf110" : "\uf00c"
          iconSpinning: root.busy
          bordered: true
          selected: true
          focusable: true
          enabled: !root.busy
          opacity: enabled ? 1 : 0.45
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: root.saveEditor()
        }

        Ui.Button {
          text: "Cancel"
          bordered: true
          focusable: true
          enabled: !root.busy
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: root.leaveEditor()
        }
      }
    }
  }

  // Single-line input backed by TextEdit (PlainText) rather than TextInput /
  // TextField: QQuickTextEdit checks clipboard availability by format only
  // (QMimeData::hasText), whereas QQuickTextInput synchronously reads
  // QMimeData::text() on clipboard changes. Explicit paste is intercepted and
  // read asynchronously with strict byte, character, and time limits.
  component RouteTextField: FocusScope {
    id: field

    property string text: ""
    property string placeholderText: ""
    property int maximumLength: 255
    property int inputMethodHints: Qt.ImhNone
    property color foreground: C.Color.foreground
    property color accent: C.Color.accent
    property color selectionTint: C.Style.selectionFillFor(foreground, accent)
    property string fontFamily: C.Style.font.family
    property int fontPixelSize: C.Style.font.body
    property real horizontalPadding: C.Style.spacing.controlPaddingX
    property real verticalPadding: C.Style.spacing.inputPaddingY
    property string helperPath: ""
    property bool hasCursor: false

    signal accepted()
    signal textEdited()
    signal keyPressed(var event)

    property bool _syncing: false
    property int _pasteSeq: 0

    readonly property bool _focused: field.activeFocus
    readonly property bool _hot: hoverHandler.hovered || field.hasCursor
    readonly property var _borderSpec: C.Border.controlSpec(
      _focused ? "focus" : (_hot ? "hover-cursor" : "normal"),
      field.foreground,
      field.accent)
    readonly property real _leftInset: horizontalPadding + C.Border.left(_borderSpec)
    readonly property real _rightInset: horizontalPadding + C.Border.right(_borderSpec)
    readonly property real _topInset: verticalPadding + C.Border.top(_borderSpec)
    readonly property real _bottomInset: verticalPadding + C.Border.bottom(_borderSpec)

    activeFocusOnTab: true
    implicitWidth: C.Style.space(220)
    implicitHeight: Math.max(
      C.Style.spacing.controlHeight,
      Math.ceil(textMetrics.height + _topInset + _bottomInset))

    function sanitize(value) {
      var cleaned = String(value || "")
        .replace(/[\r\n\t]+/g, " ")
        .replace(/[\x00-\x1f\x7f]/g, "")
      if (field.maximumLength > 0 && cleaned.length > field.maximumLength)
        cleaned = cleaned.slice(0, field.maximumLength)
      return cleaned
    }

    function insertBounded(pasted) {
      if (!field.enabled) return
      var cleaned = sanitize(pasted)
      if (cleaned === "") return
      var start = Math.min(edit.selectionStart, edit.selectionEnd)
      var end = Math.max(edit.selectionStart, edit.selectionEnd)
      var before = edit.text.slice(0, start)
      var after = edit.text.slice(end)
      var allowance = field.maximumLength > 0
        ? Math.max(0, field.maximumLength - (before.length + after.length))
        : cleaned.length
      if (allowance <= 0) return
      var insertion = cleaned.slice(0, allowance)
      var nextText = before + insertion + after
      _syncing = true
      edit.text = nextText
      edit.cursorPosition = start + insertion.length
      field.text = nextText
      _syncing = false
      field.textEdited()
    }

    function pasteFromClipboard(primary) {
      if (!field.enabled || field.helperPath === "") return
      var selectedLen = Math.abs(edit.selectionEnd - edit.selectionStart)
      var remaining = field.maximumLength > 0
        ? Math.max(0, field.maximumLength - (edit.length - selectedLen))
        : 512
      var limit = Math.min(remaining, 2048)
      if (limit <= 0) return

      _pasteSeq++
      pasteTimeout.stop()
      pasteProc.running = false
      var command = ["python3", field.helperPath, "clipboard-text", "--max-chars", String(limit)]
      if (primary) command.push("--primary")
      pasteProc.seq = _pasteSeq
      pasteProc.command = command
      pasteTimeout.restart()
      pasteProc.running = true
    }

    onTextChanged: {
      if (_syncing) return
      var next = sanitize(text)
      _syncing = true
      if (edit.text !== next) edit.text = next
      if (field.text !== next) field.text = next
      _syncing = false
    }

    Component.onCompleted: {
      _syncing = true
      edit.text = sanitize(field.text)
      _syncing = false
    }

    Component.onDestruction: {
      pasteTimeout.stop()
      pasteProc.running = false
    }

    FontMetrics {
      id: textMetrics
      font.family: field.fontFamily
      font.pixelSize: field.fontPixelSize
    }

    HoverHandler {
      id: hoverHandler
      cursorShape: Qt.IBeamCursor
    }

    Timer {
      id: pasteTimeout
      interval: 1500
      repeat: false
      onTriggered: {
        pasteProc.running = false
      }
    }

    Process {
      id: pasteProc
      running: false
      command: []
      property int seq: 0

      stdout: StdioCollector {
        waitForEnd: true
        onStreamFinished: {
          if (pasteProc.seq !== field._pasteSeq) return
          pasteTimeout.stop()
          var raw = String(text || "").trim()
          if (raw === "") return
          try {
            var parsed = JSON.parse(raw)
            if (parsed && parsed.ok && typeof parsed.text === "string")
              field.insertBounded(parsed.text)
          } catch (error) {
          }
        }
      }

      onExited: {
        if (seq === field._pasteSeq) pasteTimeout.stop()
      }
    }

    Ui.BorderSurface {
      anchors.fill: parent
      color: C.Style.controlFill(field._focused, field._hot, field.foreground, field.accent)
      borderSpec: field._borderSpec
      radius: C.Style.cornerRadius
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton
      cursorShape: Qt.IBeamCursor
      onPressed: function(mouse) {
        edit.forceActiveFocus()
        mouse.accepted = false
      }
    }

    Flickable {
      id: viewport
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.bottom: parent.bottom
      anchors.leftMargin: field._leftInset
      anchors.rightMargin: field._rightInset
      anchors.topMargin: field._topInset
      anchors.bottomMargin: field._bottomInset
      clip: true
      contentWidth: Math.max(width, edit.paintedWidth + 2)
      contentHeight: height
      flickableDirection: Flickable.HorizontalFlick
      boundsBehavior: Flickable.StopAtBounds
      interactive: contentWidth > width

      function ensureVisible(rect) {
        if (contentX >= rect.x)
          contentX = Math.max(0, rect.x)
        else if (contentX + width <= rect.x + rect.width)
          contentX = Math.max(0, rect.x + rect.width - width)
      }

      Text {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: edit.text === "" && !edit.inputMethodComposing && field.placeholderText !== ""
        text: field.placeholderText
        textFormat: Text.PlainText
        color: Qt.darker(field.foreground, 1.6)
        font.family: field.fontFamily
        font.pixelSize: field.fontPixelSize
        elide: Text.ElideRight
      }

      TextEdit {
        id: edit
        width: Math.max(viewport.width, paintedWidth + 2)
        height: viewport.height
        focus: true
        enabled: field.enabled
        textFormat: TextEdit.PlainText
        wrapMode: TextEdit.NoWrap
        verticalAlignment: TextEdit.AlignVCenter
        selectByMouse: true
        persistentSelection: false
        color: field.foreground
        selectionColor: field.selectionTint
        selectedTextColor: field.foreground
        font.family: field.fontFamily
        font.pixelSize: field.fontPixelSize
        inputMethodHints: field.inputMethodHints

        onCursorRectangleChanged: viewport.ensureVisible(cursorRectangle)

        onTextChanged: {
          if (field._syncing) return
          var sanitized = field.sanitize(text)
          if (sanitized !== text) {
            var pos = Math.min(cursorPosition, sanitized.length)
            field._syncing = true
            text = sanitized
            cursorPosition = pos
            field._syncing = false
          }
          if (field.text !== sanitized) {
            field._syncing = true
            field.text = sanitized
            field._syncing = false
          }
          field.textEdited()
        }

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          field.keyPressed(event)
          if (event.accepted) return

          if (event.matches(StandardKey.Paste)
              || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V)
              || ((event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_Insert)) {
            event.accepted = true
            field.pasteFromClipboard(false)
            return
          }
          if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            event.accepted = true
            field.accepted()
            return
          }
          if (event.key === Qt.Key_Tab) {
            var next = field.nextItemInFocusChain(true)
            if (next) next.forceActiveFocus()
            event.accepted = true
            return
          }
          if (event.key === Qt.Key_Backtab) {
            var prev = field.nextItemInFocusChain(false)
            if (prev) prev.forceActiveFocus()
            event.accepted = true
            return
          }
        }
      }

      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton
        cursorShape: Qt.IBeamCursor
        onClicked: {
          edit.forceActiveFocus()
          field.pasteFromClipboard(true)
        }
      }
    }
  }

  component ClientPicker: Item {
    id: picker

    property var values: []
    property var options: []
    property var optionsCommand: []
    property string optionsCommandCwd: ""
    property string helperPath: ""
    property string placeholderText: "Search..."
    property string emptyText: "No options"
    property string noSelectionText: "None selected"
    property string triggerLabel: ""

    property color foreground: C.Color.popups.text
    property color background: C.Color.popups.background
    property color popupBorder: C.Color.popups.border
    property color accent: C.Color.accent
    readonly property var popupBorderSpec: C.Border.localOrSurfaceSpec(
      "popups", "border", popupBorder, C.Color.popups.border, C.Style.normalBorderWidth)
    property string fontFamily: C.Style.font.family
    property int rowHeight: C.Style.spacing.controlHeight
    property int popupRowHeight: C.Style.spacing.popupRowHeight

    signal changed(var values)

    property var resolvedOptions: []
    property var filtered: []
    property string searchQuery: ""
    property bool loadingOptions: false
    property string optionsError: ""
    property int refreshSeq: 0
    readonly property int refreshTimeoutMs: 6000

    function normalizeOption(option) {
      if (option && typeof option === "object") {
        return {
          value: String(option.value),
          label: String(option.label !== undefined ? option.label : option.value),
          description: option.description ? String(option.description) : ""
        }
      }
      var text = String(option)
      return { value: text, label: text, description: "" }
    }

    function arrayFrom(source) {
      if (!source || typeof source.length !== "number" || typeof source === "string") return []
      var out = []
      for (var i = 0; i < source.length; i++) out.push(source[i])
      return out
    }

    function normalizeAll(list) {
      var out = []
      var src = arrayFrom(list)
      var seen = ({})
      for (var i = 0; i < src.length; i++) {
        var normalized = normalizeOption(src[i])
        if (!normalized.value || seen[normalized.value]) continue
        seen[normalized.value] = true
        out.push(normalized)
      }
      return out
    }

    function isSelected(value) {
      var target = String(value)
      var arr = arrayFrom(values)
      for (var i = 0; i < arr.length; i++) {
        if (String(arr[i]) === target) return true
      }
      return false
    }

    function toggleValue(value) {
      var target = String(value)
      var arr = arrayFrom(values)
      var index = arr.indexOf(target)
      if (index === -1) arr.push(target)
      else arr.splice(index, 1)
      picker.values = arr
      picker.changed(arr)
    }

    function selectionLabel() {
      var arr = arrayFrom(values)
      if (arr.length === 0) return ""
      var labels = []
      var byValue = ({})
      for (var i = 0; i < resolvedOptions.length; i++)
        byValue[resolvedOptions[i].value] = resolvedOptions[i].label
      for (var j = 0; j < arr.length; j++)
        labels.push(byValue[String(arr[j])] || String(arr[j]))
      if (labels.length <= 3) return labels.join(", ")
      return arr.length + " selected"
    }

    function recomputeFiltered() {
      var q = String(searchQuery || "").toLowerCase()
      if (!q) {
        filtered = resolvedOptions
        return
      }
      var out = []
      for (var i = 0; i < resolvedOptions.length; i++) {
        var option = resolvedOptions[i]
        if (option.label.toLowerCase().indexOf(q) !== -1
            || option.description.toLowerCase().indexOf(q) !== -1
            || option.value.toLowerCase().indexOf(q) !== -1) {
          out.push(option)
        }
      }
      filtered = out
    }

    function rebuildFromStatic() {
      resolvedOptions = normalizeAll(options)
      recomputeFiltered()
    }

    function parseCommandOutput(text) {
      var raw = String(text || "").trim()
      if (raw === "") return { options: [], error: "" }
      if (raw.charAt(0) === "[") {
        try {
          return { options: JSON.parse(raw), error: "" }
        } catch (error) {
          return { options: [], error: "Could not read open apps." }
        }
      }
      var out = []
      var lines = raw.split(/\r?\n/)
      for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim()
        if (line !== "") out.push(line)
      }
      return { options: out, error: "" }
    }

    function refresh() {
      var command = arrayFrom(optionsCommand)
      if (command.length === 0) {
        rebuildFromStatic()
        return
      }
      refreshSeq++
      loadingOptions = true
      optionsError = ""
      optionsProcess.command = command
      optionsProcess.workingDirectory = optionsCommandCwd
      optionsProcess.running = false
      optionsProcess.running = true
      refreshTimeoutTimer.restart()
    }

    implicitWidth: C.Style.spacing.searchableDropdownWidth
    implicitHeight: rowHeight

    onOptionsChanged: {
      if (!pickerPopup.opened) rebuildFromStatic()
    }

    Component.onCompleted: rebuildFromStatic()
    Component.onDestruction: {
      refreshTimeoutTimer.stop()
      optionsProcess.running = false
    }

    Timer {
      id: refreshTimeoutTimer
      interval: picker.refreshTimeoutMs
      repeat: false
      onTriggered: {
        if (!picker.loadingOptions) return
        optionsProcess.running = false
        picker.loadingOptions = false
        picker.optionsError = "Timed out while listing open apps."
      }
    }

    Process {
      id: optionsProcess
      running: false
      command: []
      property int seq: 0

      stdout: StdioCollector {
        waitForEnd: true
        onStreamFinished: {
          if (optionsProcess.seq !== picker.refreshSeq) return
          var parsed = picker.parseCommandOutput(text)
          if (parsed.error) {
            picker.optionsError = parsed.error
            picker.resolvedOptions = picker.normalizeAll(picker.options)
          } else {
            var combined = picker.arrayFrom(picker.options)
            for (var i = 0; i < parsed.options.length; i++) combined.push(parsed.options[i])
            picker.resolvedOptions = picker.normalizeAll(combined)
          }
          picker.recomputeFiltered()
          picker.loadingOptions = false
          refreshTimeoutTimer.stop()
        }
      }

      onRunningChanged: if (running) seq = picker.refreshSeq

      onExited: function(exitCode) {
        if (seq !== picker.refreshSeq) return
        refreshTimeoutTimer.stop()
        if (exitCode !== 0) {
          picker.loadingOptions = false
          picker.optionsError = "Could not list open apps."
        }
      }
    }

    Ui.BorderSurface {
      id: trigger
      anchors.fill: parent
      radius: C.Style.cornerRadius

      readonly property bool _focused: trigger.activeFocus
      readonly property bool _hot: triggerHover.hovered
      readonly property var _borderSpec: C.Border.controlSpec(
        trigger._focused ? "focus" : (trigger._hot ? "hover-cursor" : "normal"),
        picker.foreground,
        picker.accent)

      color: C.Style.controlFill(trigger._focused, trigger._hot, picker.foreground, picker.accent)
      borderSpec: _borderSpec
      activeFocusOnTab: true

      HoverHandler {
        id: triggerHover
      }

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
            || event.key === Qt.Key_Space || event.key === Qt.Key_Down) {
          pickerPopup.opened ? pickerPopup.close() : pickerPopup.open()
          event.accepted = true
        } else if (event.key === Qt.Key_Escape && pickerPopup.opened) {
          pickerPopup.close()
          event.accepted = true
        }
      }

      Text {
        textFormat: Text.PlainText
        anchors.left: parent.left
        anchors.right: chevron.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: trigger.borderLeft + C.Style.spacing.controlPaddingX
        anchors.rightMargin: trigger.borderRight + C.Style.spacing.md
        text: picker.selectionLabel() || picker.triggerLabel || picker.noSelectionText
        color: picker.selectionLabel() ? picker.foreground : Qt.darker(picker.foreground, 1.5)
        font.family: picker.fontFamily
        font.pixelSize: C.Style.font.body
        elide: Text.ElideRight
      }

      Text {
        id: chevron
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.rightMargin: trigger.borderRight + C.Style.spacing.controlGap
        text: "󰅀"
        color: Qt.darker(picker.foreground, 1.2)
        font.family: picker.fontFamily
        font.pixelSize: C.Style.font.body
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          trigger.forceActiveFocus()
          pickerPopup.opened ? pickerPopup.close() : pickerPopup.open()
        }
      }

      QQC.Popup {
        id: pickerPopup
        closePolicy: QQC.Popup.CloseOnPressOutsideParent | QQC.Popup.CloseOnEscape
        parent: trigger
        property real _anchorX: 0
        property real _anchorY: 0
        property real _availableBelow: 0
        readonly property var _windowItem: trigger.Window.window ? trigger.Window.window.contentItem : null
        readonly property real _windowHeight: _windowItem ? _windowItem.height : 0
        readonly property real _idealContent: resultList.contentHeight + C.Style.space(50)
        readonly property real _maxRowsHeight: picker.popupRowHeight * 6 + 5 * C.Style.spacing.labelGap + C.Style.space(50)

        function reposition() {
          if (!parent) return
          var point = trigger.mapToItem(parent, 0, trigger.height + C.Style.spacing.xxs)
          _anchorX = point.x
          _anchorY = point.y
          var win = _windowItem
            ? trigger.mapToItem(_windowItem, 0, trigger.height + C.Style.spacing.xxs)
            : point
          _availableBelow = Math.max(0, _windowHeight - win.y - C.Style.space(12))
        }

        x: _anchorX
        y: _anchorY
        width: trigger.width
        implicitHeight: Math.min(_availableBelow, _idealContent, _maxRowsHeight)
        padding: C.Style.spacing.hairline
        leftPadding: C.Border.left(picker.popupBorderSpec) + C.Style.spacing.hairline
        rightPadding: C.Border.right(picker.popupBorderSpec) + C.Style.spacing.hairline
        topPadding: C.Border.top(picker.popupBorderSpec) + C.Style.spacing.hairline
        bottomPadding: C.Border.bottom(picker.popupBorderSpec) + C.Style.spacing.hairline
        focus: true

        Connections {
          target: trigger
          function onXChanged() { pickerPopup.reposition() }
          function onYChanged() { pickerPopup.reposition() }
          function onWidthChanged() { pickerPopup.reposition() }
          function onHeightChanged() { pickerPopup.reposition() }
        }

        background: Ui.BorderSurface {
          color: picker.background
          borderSpec: picker.popupBorderSpec
          radius: C.Style.cornerRadius
        }

        onOpened: {
          reposition()
          picker.searchQuery = ""
          picker.refresh()
          picker.recomputeFiltered()
          Qt.callLater(function() {
            if (searchFieldLoader.item) searchFieldLoader.item.forceActiveFocus()
          })
        }

        onClosed: {
          picker.searchQuery = ""
          picker.recomputeFiltered()
        }

        contentItem: Column {
          spacing: 0

          Item {
            id: searchHeader
            width: parent.width
            height: picker.popupRowHeight + C.Style.spacing.controlPaddingX

            Row {
              anchors.fill: parent
              anchors.margins: C.Style.spacing.md
              spacing: C.Style.spacing.rowGap

              Loader {
                id: searchFieldLoader
                active: pickerPopup.opened
                width: parent.width - refreshButton.width - parent.spacing
                height: parent.height
                sourceComponent: Component {
                  RouteTextField {
                    anchors.fill: parent
                    text: picker.searchQuery
                    placeholderText: picker.placeholderText
                    maximumLength: 120
                    foreground: picker.foreground
                    accent: picker.accent
                    fontFamily: picker.fontFamily
                    fontPixelSize: C.Style.font.body
                    helperPath: picker.helperPath

                    onTextEdited: {
                      picker.searchQuery = text
                      picker.recomputeFiltered()
                      if (resultList.count > 0) resultList.currentIndex = 0
                    }

                    onKeyPressed: function(event) {
                      if (event.key === Qt.Key_Escape) {
                        pickerPopup.close()
                        event.accepted = true
                      } else if (event.key === Qt.Key_Down) {
                        if (resultList.count > 0) {
                          resultList.currentIndex = 0
                          resultList.forceActiveFocus()
                        }
                        event.accepted = true
                      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (resultList.count > 0) {
                          resultList.currentIndex = 0
                          resultList.toggleCurrent()
                        }
                        event.accepted = true
                      }
                    }
                  }
                }
              }

              Ui.BorderSurface {
                id: refreshButton
                visible: picker.arrayFrom(picker.optionsCommand).length > 0
                enabled: !picker.loadingOptions
                width: parent.height
                height: parent.height
                radius: C.Style.cornerRadius
                color: refreshHover.hovered
                  ? C.Style.hoverFillFor(picker.foreground, picker.accent)
                  : C.Style.normalFillFor(picker.foreground, picker.accent)
                borderSpec: refreshHover.hovered
                  ? C.Border.controlSpec("hover-cursor", picker.foreground, picker.accent)
                  : C.Border.controlSpec("normal", picker.foreground, picker.accent)

                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: picker.loadingOptions ? "󰦖" : "󰑐"
                  color: picker.foreground
                  font.family: picker.fontFamily
                  font.pixelSize: C.Style.font.body

                  RotationAnimator on rotation {
                    running: picker.loadingOptions && !C.Style.reduceMotion
                    from: 0
                    to: 360
                    duration: C.Style.duration(800)
                    loops: Animation.Infinite
                  }
                }

                HoverHandler { id: refreshHover }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: picker.refresh()
                }
              }
            }
          }

          Rectangle {
            width: parent.width
            height: 1
            color: C.Util.alpha(picker.foreground, 0.10)
          }

          Item {
            width: parent.width
            height: pickerPopup.height - searchHeader.height - C.Style.spacing.xxs - 1

            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              visible: resultList.count === 0
              text: picker.loadingOptions
                ? "Loading..."
                : (picker.optionsError !== "" ? picker.optionsError : picker.emptyText)
              color: Qt.darker(picker.foreground, 1.6)
              font.family: picker.fontFamily
              font.pixelSize: C.Style.font.body
            }

            ListView {
              id: resultList
              anchors.fill: parent
              spacing: C.Style.spacing.labelGap
              clip: true
              boundsBehavior: Flickable.StopAtBounds
              model: picker.filtered
              currentIndex: -1
              keyNavigationEnabled: false

              function toggleCurrent() {
                if (currentIndex < 0 || currentIndex >= picker.filtered.length) return
                picker.toggleValue(picker.filtered[currentIndex].value)
              }

              Keys.priority: Keys.BeforeItem
              Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                  pickerPopup.close()
                  event.accepted = true
                } else if (event.key === Qt.Key_Down || event.text === "j") {
                  if (resultList.currentIndex < resultList.count - 1)
                    resultList.currentIndex = resultList.currentIndex + 1
                  event.accepted = true
                } else if (event.key === Qt.Key_Up || event.text === "k") {
                  if (resultList.currentIndex <= 0) {
                    if (searchFieldLoader.item) searchFieldLoader.item.forceActiveFocus()
                    event.accepted = true
                    return
                  }
                  resultList.currentIndex = resultList.currentIndex - 1
                  event.accepted = true
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter
                           || event.key === Qt.Key_Space) {
                  resultList.toggleCurrent()
                  event.accepted = true
                }
              }

              delegate: Rectangle {
                id: optionRow
                required property var modelData
                required property int index

                readonly property bool selected: picker.isSelected(modelData.value)

                width: resultList.width
                height: Math.max(picker.popupRowHeight, rowContent.implicitHeight + C.Style.spacing.rowPaddingX)
                color: index === resultList.currentIndex
                  ? C.Style.hoverFillFor(picker.foreground, picker.accent)
                  : "transparent"

                Row {
                  id: rowContent
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.leftMargin: C.Style.spacing.controlPaddingX
                  anchors.rightMargin: C.Style.spacing.controlPaddingX
                  spacing: C.Style.spacing.rowGap

                  Ui.BorderSurface {
                    id: checkbox
                    width: C.Style.space(16)
                    height: C.Style.space(16)
                    radius: Math.max(2, C.Style.cornerRadius / 2)
                    anchors.verticalCenter: parent.verticalCenter
                    color: optionRow.selected
                      ? C.Style.selectedFillFor(picker.foreground, picker.accent)
                      : "transparent"
                    borderSpec: optionRow.selected
                      ? C.Border.controlSpec("selected", picker.foreground, picker.accent)
                      : C.Border.controlSpec("normal", picker.foreground, picker.accent)

                    Text {
                      anchors.centerIn: parent
                      visible: optionRow.selected
                      text: "✓"
                      color: C.Style.selectedStateColor(picker.foreground, picker.accent)
                      font.family: picker.fontFamily
                      font.pixelSize: Math.round(checkbox.height * 0.85)
                      font.bold: true
                    }
                  }

                  Column {
                    width: parent.width - checkbox.width - parent.spacing
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: C.Style.spacing.xxs

                    Text {
                      textFormat: Text.PlainText
                      text: optionRow.modelData.label
                      color: optionRow.index === resultList.currentIndex
                        ? C.Style.hoverStateColor(picker.foreground, picker.accent)
                        : picker.foreground
                      font.family: picker.fontFamily
                      font.pixelSize: C.Style.font.body
                      elide: Text.ElideRight
                      width: parent.width
                    }

                    Text {
                      textFormat: Text.PlainText
                      visible: text !== ""
                      text: optionRow.modelData.description
                      color: Qt.darker(picker.foreground, 1.5)
                      font.family: picker.fontFamily
                      font.pixelSize: C.Style.font.caption
                      elide: Text.ElideRight
                      width: parent.width
                    }
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onPositionChanged: resultList.currentIndex = optionRow.index
                  onClicked: picker.toggleValue(optionRow.modelData.value)
                }
              }
            }
          }
        }
      }
    }
  }

  component BrowserChoices: Column {
    id: choices

    property string label: ""
    property string value: ""
    property var options: []

    signal changed(string value)

    spacing: C.Style.space(8)

    Text {
      visible: choices.label !== ""
      width: parent.width
      text: choices.label
      textFormat: Text.PlainText
      color: root.muted
      font.family: root.fontFamily
      font.pixelSize: C.Style.font.caption
      font.bold: true
      font.letterSpacing: 0.8
    }

    Flow {
      visible: choices.options && choices.options.length > 0
      width: parent.width
      height: childrenRect.height
      spacing: C.Style.spacing.md

      Repeater {
        model: choices.options || []

        Ui.Button {
          required property var modelData
          text: Model.plainText(modelData.label || modelData.value)
          tooltipText: Model.plainText(modelData.description || "")
          bordered: true
          selected: String(choices.value) === String(modelData.value || modelData.desktopId || "")
          focusable: true
          horizontalPadding: C.Style.space(9)
          verticalPadding: C.Style.space(5)
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: choices.changed(String(modelData.value || modelData.desktopId || ""))
          onActiveFocusChanged: if (activeFocus) root.reveal(this)
        }
      }
    }

    Text {
      visible: !choices.options || choices.options.length === 0
      width: parent.width
      text: "No installed browsers found"
      color: root.muted
      font.family: root.fontFamily
      font.pixelSize: C.Style.font.bodySmall
      font.italic: true
    }
  }

  component RuleCard: Ui.BorderSurface {
    id: card

    required property var rule
    required property int ruleIndex

    width: parent ? parent.width : implicitWidth
    height: cardColumn.implicitHeight + C.Style.space(24)
    radius: C.Style.cornerRadius
    color: C.Style.normalFillFor(root.foreground, root.accent)
    borderSpec: C.Border.controlSpec("normal", root.foreground, root.accent)

    Column {
      id: cardColumn
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      anchors.leftMargin: C.Style.space(12)
      anchors.rightMargin: C.Style.space(12)
      spacing: C.Style.space(8)

      Item {
        width: parent.width
        height: Math.max(routeNumber.height, routeName.implicitHeight, destination.implicitHeight)

        Ui.BorderSurface {
          id: routeNumber
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          width: C.Style.space(30)
          height: C.Style.space(26)
          radius: C.Style.cornerRadius
          color: C.Style.selectedFillFor(root.foreground, root.accent)
          borderSpec: C.Border.controlSpec("selected", root.foreground, root.accent)

          Text {
            anchors.centerIn: parent
            text: String(card.ruleIndex + 1).padStart(2, "0")
            color: root.accent
            font.family: root.fontFamily
            font.pixelSize: C.Style.font.caption
            font.bold: true
          }
        }

        Text {
          id: routeName
          anchors.left: routeNumber.right
          anchors.leftMargin: C.Style.space(10)
          anchors.right: destination.left
          anchors.rightMargin: C.Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          text: String(card.rule.name || "Unnamed route")
          textFormat: Text.PlainText
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: C.Style.font.subtitle
          font.bold: true
          elide: Text.ElideRight
        }

        Text {
          id: destination
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(implicitWidth, parent.width * 0.45)
          text: "→  " + Model.destinationLabel(card.rule.browser, card.rule.profile, root.browsers)
          textFormat: Text.PlainText
          color: root.accent
          font.family: root.fontFamily
          font.pixelSize: C.Style.font.bodySmall
          font.bold: true
          horizontalAlignment: Text.AlignRight
          elide: Text.ElideRight
        }
      }

      Text {
        width: parent.width
        text: Model.triggerSummary(card.rule)
        textFormat: Text.PlainText
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: C.Style.font.bodySmall
        wrapMode: Text.WordWrap
      }

      Flow {
        width: parent.width
        height: childrenRect.height
        spacing: C.Style.spacing.md

        Ui.Button {
          text: "Up"
          bordered: true
          focusable: true
          enabled: !root.busy && card.ruleIndex > 0
          opacity: enabled ? 1 : 0.35
          horizontalPadding: C.Style.space(8)
          verticalPadding: C.Style.space(4)
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: root.moveRule(card.ruleIndex, -1)
        }

        Ui.Button {
          text: "Down"
          bordered: true
          focusable: true
          enabled: !root.busy && card.ruleIndex < root.rules.length - 1
          opacity: enabled ? 1 : 0.35
          horizontalPadding: C.Style.space(8)
          verticalPadding: C.Style.space(4)
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: root.moveRule(card.ruleIndex, 1)
        }

        Ui.Button {
          text: "Edit"
          bordered: true
          focusable: true
          enabled: !root.busy
          horizontalPadding: C.Style.space(8)
          verticalPadding: C.Style.space(4)
          foreground: root.foreground
          fontFamily: root.fontFamily
          onClicked: root.beginEdit(card.ruleIndex)
        }

        Ui.Button {
          text: "Delete"
          bordered: true
          focusable: true
          enabled: !root.busy
          horizontalPadding: C.Style.space(8)
          verticalPadding: C.Style.space(4)
          foreground: root.urgent
          accent: root.urgent
          fontFamily: root.fontFamily
          onClicked: root.askDelete(card.ruleIndex)
        }
      }
    }
  }
}
