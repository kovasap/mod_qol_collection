"use strict";

// Rich Scrollable Keybinds Manager embedded in QoL Collection's MSU Mod Settings "Keybinds" page.
// Features:
//   - Scrollable 3-column table: Action | Bind 1 | Bind 2 (+ Reset / Remove controls).
//   - Live Squirrel-backed key & mouse button capture (Keyboard, Ctrl/Shift/Alt combos,
//     Middle Click, Side Mouse 4, Side Mouse 5, Right Click, Scroll Wheel Up/Down).
//   - Covers Ability Slots 1-12, Specific Skills (overriding ability slots), Quick Bag Swaps,
//     Camera Elevation/Pan/Zoom, Vanilla (MSU), Reforged, Hardened, Extra Keybinds, and other MSU mods.
//   - Category filter tabs, search filter, conflict/override indicators, and "+ Add Specific Skill".
(function()
{
	if (typeof QoLCollection === 'undefined')
		window.QoLCollection = {};

	var KEY_LABELS = {
		'leftclick': 'Left Click',
		'rightclick': 'Right Click',
		'middleclick': 'Middle Click',
		'sidebackward': 'Mouse 4',
		'sideforward': 'Mouse 5',
		'wheelup': 'Wheel Up',
		'wheeldown': 'Wheel Down',
		'escape': 'Esc',
		'backspace': 'Bksp',
		'delete': 'Del',
		'insert': 'Ins',
		'pageup': 'PgUp',
		'pagedown': 'PgDn',
		'space': 'Space',
		'enter': 'Enter',
		'return': 'Enter',
		'tab': 'Tab',
		'ctrl': 'Ctrl',
		'shift': 'Shift',
		'alt': 'Alt',
		'up': 'Up',
		'down': 'Down',
		'left': 'Left',
		'right': 'Right',
		'home': 'Home',
		'end': 'End',
		'n0': 'Num 0',
		'n1': 'Num 1',
		'n2': 'Num 2',
		'n3': 'Num 3',
		'n4': 'Num 4',
		'n5': 'Num 5',
		'n6': 'Num 6',
		'n7': 'Num 7',
		'n8': 'Num 8',
		'n9': 'Num 9'
	};

	var CATEGORY_ORDER = [
		{ id: 'slots',      title: 'Ability Slots (Index 1\u201312)' },
		{ id: 'skills',     title: 'Specific Skills (Override Ability Slots)' },
		{ id: 'extra',      title: 'Bag Swaps, Camera & Tactical QoL' },
		{ id: 'combat',     title: 'Combat Actions (Vanilla / Reforged / Hardened)' },
		{ id: 'general',    title: 'Character Screen & General' },
		{ id: 'world',      title: 'World Map' },
		{ id: 'extra_mod',  title: 'Extra Keybinds (Mod)' },
		{ id: 'other_mods', title: 'Other Installed Mods' }
	];

	var FILTER_TABS = [
		{ id: 'all',     label: 'All' },
		{ id: 'slots',   label: 'Slots' },
		{ id: 'skills',  label: 'Skills' },
		{ id: 'extra',   label: 'Bag & Cam' },
		{ id: 'combat',  label: 'Combat' },
		{ id: 'general', label: 'General' },
		{ id: 'world',   label: 'World' },
		{ id: 'mods',    label: 'Other Mods' }
	];

	function formatKeyToken( _tok )
	{
		if (!_tok)
			return '';
		var low = ('' + _tok).toLowerCase();
		if (KEY_LABELS.hasOwnProperty(low))
			return KEY_LABELS[low];
		if (low.length === 1)
			return low.toUpperCase();
		if (low.charAt(0) === 'f' && low.length <= 3 && !isNaN(parseInt(low.slice(1), 10)))
			return low.toUpperCase();
		return low.charAt(0).toUpperCase() + low.slice(1);
	}

	function formatCombo( _combo )
	{
		if (!_combo || typeof _combo !== 'string')
			return '';
		var parts = _combo.split('+');
		var out = [];
		for (var i = 0; i < parts.length; ++i)
		{
			if (parts[i])
				out.push(formatKeyToken(parts[i]));
		}
		return out.join(' + ');
	}

	var QoL_KeybindsUI = function( _settingsScreen )
	{
		this.mScreen = _settingsScreen;
		this.mRoot = null;
		this.mTableWrap = null;
		this.mTbody = null;
		this.mStatusEl = null;
		this.mSearchInput = null;
		this.mSkillSelect = null;
		this.mFilterBar = null;

		this.mRows = [];
		this.mAvailableSkills = [];
		this.mActiveCategory = 'all';
		this.mSearchText = '';
		this.mCapturing = null; // { actionId, slot, actionName }
		this.mStatusMessage = '';
		this.mStatusError = false;
	};

	QoL_KeybindsUI.prototype.mount = function( _container )
	{
		var self = this;
		this.unmount();

		this.mRoot = $('<div class="qol-kb-panel"/>');
		_container.append(this.mRoot);

		// 1. Top Toolbar: Category Filter Pills + Search + Reset All
		var toolbar = $('<div class="qol-kb-toolbar"/>');
		this.mRoot.append(toolbar);

		this.mFilterBar = $('<div class="qol-kb-filters"/>');
		toolbar.append(this.mFilterBar);

		var searchWrap = $('<div class="qol-kb-toolbar-right"/>');
		toolbar.append(searchWrap);

		this.mSearchInput = $('<input type="text" class="qol-kb-search" placeholder="Search actions or keys..." spellcheck="false"/>');
		this.mSearchInput.val(this.mSearchText);
		this.mSearchInput.on('input.qolkb', function()
		{
			self.mSearchText = $(this).val() || '';
			self.renderTableBody(false);
		});
		this.mSearchInput.on('keydown.qolkb keyup.qolkb', function( _ev )
		{
			_ev.stopPropagation();
		});
		searchWrap.append(this.mSearchInput);

		var resetAllBtn = $('<button type="button" class="qol-kb-btn qol-kb-reset-all" title="Reset all QoL, Vanilla, Reforged, and Extra Keybinds to defaults">Reset All</button>');
		resetAllBtn.on('click.qolkb', function( _ev )
		{
			_ev.preventDefault();
			_ev.stopPropagation();
			self.cancelCapture();
			self.callSQ('QoL_resetAllKeybinds', null, function( _data )
			{
				self.setStatus('All keybinds reset to defaults.', false);
				self.applyTableData(_data, false);
			});
		});
		searchWrap.append(resetAllBtn);

		// 2. Status / Capture Banner
		this.mStatusEl = $('<div class="qol-kb-status"/>');
		this.mRoot.append(this.mStatusEl);
		this.updateStatusBar();

		// 3. Sticky Column Header + Scrollable Table Body
		var headerRow = $(
			'<div class="qol-kb-table-head">' +
				'<div class="qol-kb-col-action">Action</div>' +
				'<div class="qol-kb-col-bind">Bind 1</div>' +
				'<div class="qol-kb-col-bind">Bind 2</div>' +
				'<div class="qol-kb-col-ctrl">Reset</div>' +
			'</div>'
		);
		this.mRoot.append(headerRow);

		this.mTableWrap = $('<div class="qol-kb-table-scroll"/>');
		this.mTbody = $('<div class="qol-kb-table-body"/>');
		this.mTableWrap.append(this.mTbody);
		this.mRoot.append(this.mTableWrap);

		// 4. Footer: "+ Add Specific Skill Bind"
		var footer = $('<div class="qol-kb-footer"/>');
		this.mRoot.append(footer);

		footer.append($('<span class="qol-kb-footer-label">Add Specific Skill Override:</span>'));
		this.mSkillSelect = $('<select class="qol-kb-skill-select"/>');
		footer.append(this.mSkillSelect);

		var addSkillBtn = $('<button type="button" class="qol-kb-btn qol-kb-add-skill">+ Add Skill</button>');
		addSkillBtn.on('click.qolkb', function( _ev )
		{
			_ev.preventDefault();
			_ev.stopPropagation();
			self.cancelCapture();
			var sid = self.mSkillSelect.val();
			if (!sid)
				return;
			var optText = self.mSkillSelect.find('option:selected').text() || sid;
			self.callSQ('QoL_addCustomSkill', { id: sid, name: optText }, function( _data )
			{
				self.setStatus('Added specific skill bind: ' + optText, false);
				self.applyTableData(_data, false);
				if (self.mActiveCategory !== 'all' && self.mActiveCategory !== 'skills')
				{
					self.mActiveCategory = 'skills';
					self.renderFilterTabs();
					self.renderTableBody(false);
				}
			});
		});
		footer.append(addSkillBtn);

		this.renderFilterTabs();
		this.requestTableData();
	};

	QoL_KeybindsUI.prototype.unmount = function()
	{
		this.cancelCapture();
		if (this.mRoot !== null)
		{
			this.mRoot.remove();
			this.mRoot = null;
		}
		this.mTableWrap = null;
		this.mTbody = null;
		this.mStatusEl = null;
		this.mSearchInput = null;
		this.mSkillSelect = null;
		this.mFilterBar = null;
	};

	QoL_KeybindsUI.prototype.callSQ = function( _fn, _arg, _cb )
	{
		if (this.mScreen === null || this.mScreen.mSQHandle === null || typeof SQ === 'undefined')
			return;
		if (_arg !== undefined && _arg !== null)
		{
			if (typeof _cb === 'function')
				SQ.call(this.mScreen.mSQHandle, _fn, _arg, _cb);
			else
				SQ.call(this.mScreen.mSQHandle, _fn, _arg);
		}
		else
		{
			if (typeof _cb === 'function')
				SQ.call(this.mScreen.mSQHandle, _fn, null, _cb);
			else
				SQ.call(this.mScreen.mSQHandle, _fn);
		}
	};

	QoL_KeybindsUI.prototype.requestTableData = function()
	{
		var self = this;
		this.callSQ('QoL_queryKeybindTable', null, function( _data )
		{
			self.applyTableData(_data, false);
		});
	};

	QoL_KeybindsUI.prototype.applyTableData = function( _data, _preserveScroll )
	{
		if (_data === null || _data === undefined)
			return;

		this.mRows = jQuery.isArray(_data.rows) ? _data.rows : [];
		this.mAvailableSkills = jQuery.isArray(_data.availableSkills) ? _data.availableSkills : [];
		this.renderFilterTabs();
		this.renderSkillDropdown();
		this.renderTableBody(_preserveScroll !== false);
	};

	QoL_KeybindsUI.prototype.setStatus = function( _msg, _isError )
	{
		this.mStatusMessage = _msg || '';
		this.mStatusError = (_isError === true);
		this.updateStatusBar();
	};

	QoL_KeybindsUI.prototype.updateStatusBar = function()
	{
		if (this.mStatusEl === null)
			return;

		this.mStatusEl.removeClass('is-listening is-error');
		if (this.mCapturing !== null)
		{
			this.mStatusEl.addClass('is-listening');
			this.mStatusEl.text(
				'Listening for "' + this.mCapturing.actionName + '" (Bind ' + this.mCapturing.slot +
				') \u2014 Press any key, Ctrl/Shift/Alt combo, Middle Click, Mouse 4/5, Right Click, or Wheel (Esc to cancel)'
			);
			return;
		}

		if (this.mStatusMessage !== '')
		{
			if (this.mStatusError)
				this.mStatusEl.addClass('is-error');
			this.mStatusEl.text(this.mStatusMessage);
			return;
		}

		this.mStatusEl.text(
			'Click Bind 1 or Bind 2 to assign Keyboard, Modifiers, Middle Click, Side Mouse 4/5, Right Click, or Scroll Wheel. Specific Skills override Ability Slots.'
		);
	};

	QoL_KeybindsUI.prototype.startCapture = function( _row, _slot )
	{
		if (this.mCapturing !== null && this.mCapturing.actionId === _row.id && this.mCapturing.slot === _slot)
		{
			this.cancelCapture();
			return;
		}

		if (this.mSearchInput !== null)
			this.mSearchInput.blur();

		this.mCapturing = {
			actionId: _row.id,
			slot: _slot,
			actionName: _row.name,
			isJS: (_row.isJS === true)
		};
		this.mStatusMessage = '';
		this.mStatusError = false;
		this.updateStatusBar();
		this.highlightListeningCell();

		this.callSQ('QoL_startKeyCapture', {
			actionId: _row.id,
			slot: _slot,
			isJS: (_row.isJS === true)
		});
	};

	QoL_KeybindsUI.prototype.cancelCapture = function()
	{
		if (this.mCapturing === null)
			return;
		this.mCapturing = null;
		this.callSQ('QoL_cancelKeyCapture');
		this.updateStatusBar();
		this.highlightListeningCell();
	};

	QoL_KeybindsUI.prototype.onKeyCaptured = function( _payload )
	{
		this.mCapturing = null;
		if (_payload && _payload.error)
		{
			this.setStatus(_payload.error, true);
		}
		else if (_payload && _payload.combo)
		{
			this.setStatus('Bound to ' + formatCombo(_payload.combo) + '.', false);
		}
		else
		{
			this.setStatus('', false);
		}

		if (_payload && _payload.tableData)
			this.applyTableData(_payload.tableData, true);
		else
			this.highlightListeningCell();
	};

	QoL_KeybindsUI.prototype.onKeyCaptureCancelled = function()
	{
		this.mCapturing = null;
		this.setStatus('Key capture cancelled.', false);
		this.highlightListeningCell();
	};

	QoL_KeybindsUI.prototype.onTableUpdated = function( _payload )
	{
		this.mCapturing = null;
		if (_payload && _payload.error)
			this.setStatus(_payload.error, true);
		else
			this.setStatus('Keybinds updated.', false);

		if (_payload && _payload.tableData)
			this.applyTableData(_payload.tableData, true);
	};

	QoL_KeybindsUI.prototype.highlightListeningCell = function()
	{
		if (this.mTbody === null)
			return;

		this.mTbody.find('.qol-kb-bind-btn.is-listening').each(function()
		{
			var el = $(this);
			el.removeClass('is-listening');
			el.find('.qol-kb-bind-text').text(el.data('qol-label') || '\u2014');
		});

		if (this.mCapturing === null)
			return;

		var aid = this.mCapturing.actionId;
		var slot = this.mCapturing.slot;
		this.mTbody.find('.qol-kb-bind-btn').each(function()
		{
			var el = $(this);
			if (el.data('qol-aid') === aid && el.data('qol-slot') === slot)
			{
				el.addClass('is-listening');
				el.find('.qol-kb-bind-text').text('Press key...');
			}
		});
	};

	QoL_KeybindsUI.prototype.hasOtherModsRows = function()
	{
		for (var i = 0; i < this.mRows.length; ++i)
		{
			var cat = this.mRows[i].category;
			if (cat === 'extra_mod' || cat === 'other_mods')
				return true;
		}
		return false;
	};

	QoL_KeybindsUI.prototype.renderFilterTabs = function()
	{
		if (this.mFilterBar === null)
			return;

		var self = this;
		var showMods = this.hasOtherModsRows();
		this.mFilterBar.empty();

		for (var i = 0; i < FILTER_TABS.length; ++i)
		{
			var tab = FILTER_TABS[i];
			if (tab.id === 'mods' && !showMods)
				continue;

			(function( _tab )
			{
				var btn = $('<button type="button" class="qol-kb-tab"/>').text(_tab.label);
				if (self.mActiveCategory === _tab.id)
					btn.addClass('is-active');
				btn.on('click.qolkb', function( _ev )
				{
					_ev.preventDefault();
					_ev.stopPropagation();
					self.cancelCapture();
					self.mActiveCategory = _tab.id;
					self.renderFilterTabs();
					self.renderTableBody(false);
				});
				self.mFilterBar.append(btn);
			})(tab);
		}
	};

	QoL_KeybindsUI.prototype.renderSkillDropdown = function()
	{
		if (this.mSkillSelect === null)
			return;

		this.mSkillSelect.empty();
		if (this.mAvailableSkills.length === 0)
		{
			this.mSkillSelect.append('<option value="">(All known skills added)</option>');
			return;
		}

		for (var i = 0; i < this.mAvailableSkills.length; ++i)
		{
			var sk = this.mAvailableSkills[i];
			var opt = $('<option/>').val(sk.id).text(sk.name);
			this.mSkillSelect.append(opt);
		}
	};

	QoL_KeybindsUI.prototype.rowMatchesFilter = function( _row )
	{
		if (this.mActiveCategory !== 'all')
		{
			if (this.mActiveCategory === 'mods')
			{
				if (_row.category !== 'extra_mod' && _row.category !== 'other_mods')
					return false;
			}
			else if (_row.category !== this.mActiveCategory)
			{
				return false;
			}
		}

		var q = (this.mSearchText || '').toLowerCase().replace(/^\s+|\s+$/g, '');
		if (q !== '')
		{
			var hay = (_row.name + ' ' + (_row.source || '') + ' ' + (_row.desc || '') + ' ' +
				formatCombo(_row.bind1) + ' ' + formatCombo(_row.bind2) + ' ' +
				(_row.bind1 || '') + ' ' + (_row.bind2 || '')).toLowerCase();
			if (hay.indexOf(q) === -1)
				return false;
		}

		return true;
	};

	QoL_KeybindsUI.prototype.createBindCell = function( _row, _slot )
	{
		var self = this;
		var raw = (_slot === 1) ? (_row.bind1 || '') : (_row.bind2 || '');
		var label = raw !== '' ? formatCombo(raw) : '\u2014';
		var conflict = (_slot === 1) ? (_row.conflict1 || '') : (_row.conflict2 || '');
		var isOverride = (_slot === 1) ? (_row.override1 === true) : (_row.override2 === true);

		var cell = $('<div class="qol-kb-col-bind"/>');
		var btn = $('<div class="qol-kb-bind-btn"/>');
		btn.data('qol-aid', _row.id);
		btn.data('qol-slot', _slot);
		btn.data('qol-label', label);

		if (raw === '')
			btn.addClass('is-empty');
		if (conflict !== '')
		{
			if (isOverride)
			{
				btn.addClass('is-override');
				btn.attr('title', (_row.kind === 'skill' ? 'Overrides: ' : 'Overridden by: ') + conflict);
			}
			else
			{
				btn.addClass('is-conflict');
				btn.attr('title', 'Also bound to: ' + conflict);
			}
		}

		var textSpan = $('<span class="qol-kb-bind-text"/>').text(label);
		btn.append(textSpan);

		if (raw !== '')
		{
			var clearBtn = $('<span class="qol-kb-clear" title="Clear bind">\u00d7</span>');
			clearBtn.on('click.qolkb', function( _ev )
			{
				_ev.preventDefault();
				_ev.stopPropagation();
				self.cancelCapture();
				self.callSQ('QoL_setKeybindSlot', { actionId: _row.id, slot: _slot, combo: '' }, function( _res )
				{
					if (_res && _res.error)
						self.setStatus(_res.error, true);
					else
						self.setStatus('Cleared Bind ' + _slot + ' for ' + _row.name + '.', false);
					if (_res && _res.data)
						self.applyTableData(_res.data, true);
				});
			});
			btn.append(clearBtn);
		}

		btn.on('click.qolkb', function( _ev )
		{
			_ev.preventDefault();
			_ev.stopPropagation();
			self.startCapture(_row, _slot);
		});

		cell.append(btn);
		return cell;
	};

	QoL_KeybindsUI.prototype.renderTableBody = function( _preserveScroll )
	{
		if (this.mTbody === null || this.mTableWrap === null)
			return;

		var self = this;
		var prevScroll = _preserveScroll ? this.mTableWrap[0].scrollTop : 0;
		this.mTbody.empty();

		var grouped = {};
		for (var i = 0; i < this.mRows.length; ++i)
		{
			var row = this.mRows[i];
			if (!this.rowMatchesFilter(row))
				continue;
			if (!grouped[row.category])
				grouped[row.category] = [];
			grouped[row.category].push(row);
		}

		var renderedCount = 0;
		for (var c = 0; c < CATEGORY_ORDER.length; ++c)
		{
			var cat = CATEGORY_ORDER[c];
			var list = grouped[cat.id];
			if (!list || list.length === 0)
				continue;

			var secHeader = $('<div class="qol-kb-section-row"/>').text(cat.title);
			this.mTbody.append(secHeader);

			for (var r = 0; r < list.length; ++r)
			{
				(function( _row, _idx )
				{
					var rowEl = $('<div class="qol-kb-row"/>');
					if (_idx % 2 === 1)
						rowEl.addClass('is-alt');

					// Action column
					var actCol = $('<div class="qol-kb-col-action"/>');
					if (_row.desc)
						actCol.attr('title', _row.desc);

					var nameSpan = $('<span class="qol-kb-action-name"/>').text(_row.name);
					actCol.append(nameSpan);

					var badgeText = '';
					var badgeCls = 'qol-kb-badge';
					if (_row.kind === 'skill')
					{
						badgeText = 'Override';
						badgeCls += ' qol-kb-badge-override';
					}
					else if (_row.source && _row.source !== 'QoL')
					{
						badgeText = _row.source;
					}
					if (badgeText !== '')
						actCol.append($('<span class="' + badgeCls + '"/>').text(badgeText));

					if (_row.isJS === true)
						actCol.append($('<span class="qol-kb-badge qol-kb-badge-js" title="UI-only keybind (keyboard only)">JS</span>'));

					if (_row.extraCount > 0)
						actCol.append($('<span class="qol-kb-badge" title="Preserves ' + _row.extraCount + ' additional vanilla fallback key(s)">+' + _row.extraCount + '</span>'));

					rowEl.append(actCol);

					// Bind 1 & Bind 2 columns
					rowEl.append(self.createBindCell(_row, 1));
					rowEl.append(self.createBindCell(_row, 2));

					// Reset / Remove column
					var ctrlCol = $('<div class="qol-kb-col-ctrl"/>');
					var defHint = 'Reset to default (' + (formatCombo(_row.default1) || 'Unbound') +
						(_row.default2 ? ' / ' + formatCombo(_row.default2) : '') + ')';
					var resetBtn = $('<button type="button" class="qol-kb-icon-btn qol-kb-reset-row"/>')
						.text('\u21ba')
						.attr('title', defHint);
					if (_row.isModified)
						resetBtn.addClass('is-modified');
					resetBtn.on('click.qolkb', function( _ev )
					{
						_ev.preventDefault();
						_ev.stopPropagation();
						self.cancelCapture();
						self.callSQ('QoL_resetKeybindAction', { actionId: _row.id }, function( _data )
						{
							self.setStatus('Reset ' + _row.name + ' to default.', false);
							self.applyTableData(_data, true);
						});
					});
					ctrlCol.append(resetBtn);

					if (_row.removable === true && _row.customSkillId)
					{
						var remBtn = $('<button type="button" class="qol-kb-icon-btn qol-kb-remove-row" title="Remove custom skill bind">\u00d7</button>');
						remBtn.on('click.qolkb', function( _ev )
						{
							_ev.preventDefault();
							_ev.stopPropagation();
							self.cancelCapture();
							self.callSQ('QoL_removeCustomSkill', { id: _row.customSkillId }, function( _data )
							{
								self.setStatus('Removed custom skill bind: ' + _row.name, false);
								self.applyTableData(_data, true);
							});
						});
						ctrlCol.append(remBtn);
					}

					rowEl.append(ctrlCol);
					self.mTbody.append(rowEl);
				})(list[r], r);
				++renderedCount;
			}
		}

		if (renderedCount === 0)
		{
			this.mTbody.append($('<div class="qol-kb-empty">No matching keybinds found.</div>'));
		}

		if (_preserveScroll)
			this.mTableWrap[0].scrollTop = prevScroll;

		if (this.mCapturing !== null)
			this.highlightListeningCell();
	};

	QoLCollection.KeybindsUI = QoL_KeybindsUI;

	// Hook MSU's ModSettingsScreen so our "Keybinds" page renders the rich table
	if (typeof ModSettingsScreen !== 'undefined')
	{
		var origSwitchToPage = ModSettingsScreen.prototype.switchToPage;
		ModSettingsScreen.prototype.switchToPage = function( _panel, _page )
		{
			if (this.mQoL_KeybindsUI !== undefined && this.mQoL_KeybindsUI !== null)
			{
				this.mQoL_KeybindsUI.unmount();
			}

			origSwitchToPage.call(this, _panel, _page);

			if (_panel !== null && _panel !== undefined && _panel.id === 'mod_qol_collection' &&
				_page !== null && _page !== undefined && _page.id === 'Keybinds')
			{
				this.mModPageScrollContainer.empty();
				if (this.mQoL_KeybindsUI === undefined || this.mQoL_KeybindsUI === null)
					this.mQoL_KeybindsUI = new QoL_KeybindsUI(this);
				this.mQoL_KeybindsUI.mount(this.mModPageScrollContainer);
			}
		};

		var origHide = ModSettingsScreen.prototype.hide;
		ModSettingsScreen.prototype.hide = function()
		{
			if (this.mQoL_KeybindsUI !== undefined && this.mQoL_KeybindsUI !== null)
				this.mQoL_KeybindsUI.unmount();
			origHide.call(this);
		};

		var origDestroyDIV = ModSettingsScreen.prototype.destroyDIV;
		ModSettingsScreen.prototype.destroyDIV = function()
		{
			if (this.mQoL_KeybindsUI !== undefined && this.mQoL_KeybindsUI !== null)
			{
				this.mQoL_KeybindsUI.unmount();
				this.mQoL_KeybindsUI = null;
			}
			origDestroyDIV.call(this);
		};

		// Squirrel -> JS callbacks for live key/mouse capture
		ModSettingsScreen.prototype.QoL_onKeyCaptured = function( _payload )
		{
			if (this.mQoL_KeybindsUI !== undefined && this.mQoL_KeybindsUI !== null)
				this.mQoL_KeybindsUI.onKeyCaptured(_payload);
		};

		ModSettingsScreen.prototype.QoL_onKeyCaptureCancelled = function()
		{
			if (this.mQoL_KeybindsUI !== undefined && this.mQoL_KeybindsUI !== null)
				this.mQoL_KeybindsUI.onKeyCaptureCancelled();
		};

		ModSettingsScreen.prototype.QoL_onKeybindsTableUpdated = function( _payload )
		{
			if (this.mQoL_KeybindsUI !== undefined && this.mQoL_KeybindsUI !== null)
				this.mQoL_KeybindsUI.onTableUpdated(_payload);
		};
	}
})();
