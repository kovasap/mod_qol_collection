"use strict";

// Character Screen enhancements:
// 1. Widens the roster UI without distorting background artwork and moves abilities/traits
//    into a vertical column between the left character panel and right stash/perks/formation panel.
// 2. Adds a persistent free-form Build Notes text field in the former abilities/traits slot.
// 3. Allows left/right clicking levelable stat icons to toggle green up / red down priority arrows,
//    persisted in save files and displayed on both the Character Screen and Level Up dialog.
// 4. Displays Build Notes on a brown panel directly below the Level Up dialog.
// 5. Adds the Endgame Potential (expected Level-11 stats) toggle ported from mod_balanced_backgrounds.

(function ()
{
	if (typeof QoLCollection === 'undefined')
	{
		window.QoLCollection = {};
	}

	if (QoLCollection.ShowEndgamePotential === undefined)
	{
		QoLCollection.ShowEndgamePotential = false;
	}
	QoLCollection.ActiveStatsModule = null;
	QoLCollection.ActiveBuildNotesModule = null;

	var LEVELABLE_STATS = [
		{ rowKey: 'Hitpoints',    altRowKeys: [],                             iconName: 'health.png',         projKey: 'qolProjHitpoints' },
		{ rowKey: 'Fatigue',      altRowKeys: ['MaximumFatigue', 'Stamina'],  iconName: 'fatigue.png',        projKey: 'qolProjFatigue' },
		{ rowKey: 'Bravery',      altRowKeys: ['Resolve'],                    iconName: 'bravery.png',        projKey: 'qolProjBravery' },
		{ rowKey: 'Initiative',   altRowKeys: [],                             iconName: 'initiative.png',     projKey: 'qolProjInitiative' },
		{ rowKey: 'MeleeSkill',   altRowKeys: [],                             iconName: 'melee_skill.png',    projKey: 'qolProjMeleeSkill' },
		{ rowKey: 'RangeSkill',   altRowKeys: ['RangedSkill'],                iconName: 'ranged_skill.png',   projKey: 'qolProjRangeSkill' },
		{ rowKey: 'MeleeDefense', altRowKeys: [],                             iconName: 'melee_defense.png',  projKey: 'qolProjMeleeDefense' },
		{ rowKey: 'RangeDefense', altRowKeys: ['RangedDefense'],              iconName: 'ranged_defense.png', projKey: 'qolProjRangeDefense' }
	];

	function findStatsRowInMap(_rows, _entry)
	{
		if (!_rows || !_entry)
			return null;

		if (_rows[_entry.rowKey])
			return _rows[_entry.rowKey];

		if (_entry.altRowKeys)
		{
			for (var i = 0; i < _entry.altRowKeys.length; ++i)
			{
				if (_rows[_entry.altRowKeys[i]])
					return _rows[_entry.altRowKeys[i]];
			}
		}

		if (_entry.iconName)
		{
			for (var key in _rows)
			{
				if (!_rows.hasOwnProperty(key))
					continue;
				var candidate = _rows[key];
				if (candidate && typeof candidate.IconPath === 'string' && candidate.IconPath.indexOf(_entry.iconName) !== -1)
					return candidate;
			}
		}

		return null;
	}

	function findStatsRow(_module, _entry)
	{
		if (!_module || !_entry)
			return null;

		return findStatsRowInMap(_module.mMiddleStatsRows, _entry)
			|| findStatsRowInMap(_module.mLeftStatsRows, _entry)
			|| findStatsRowInMap(_module.mRightStatsRows, _entry);
	}

	function getBrotherBuildNotes(_brother)
	{
		if (!_brother)
			return '';
		var ch = _brother[CharacterScreenIdentifier.Entity.Character.Key];
		if (ch && typeof ch.qolBuildNotes === 'string')
			return ch.qolBuildNotes;
		return '';
	}

	function saveBrotherBuildNotes(_dataSource, _brother, _text)
	{
		if (!_dataSource || !_brother)
			return;

		var text = typeof _text === 'string' ? _text : '';
		if (text.length > 500)
			text = text.substring(0, 500);

		var ch = _brother[CharacterScreenIdentifier.Entity.Character.Key];
		if (ch)
			ch.qolBuildNotes = text;

		if (_dataSource.mSQHandle !== null && _brother.id !== undefined)
		{
			SQ.call(_dataSource.mSQHandle, 'QoL_onUpdateBuildNotes', [_brother.id, text]);
		}
	}

	function getBrotherStatPriority(_brother, _statKey)
	{
		if (!_brother)
			return 0;
		var stats = _brother[CharacterScreenIdentifier.Entity.Stats];
		if (stats && stats.qolStatPriorities && typeof stats.qolStatPriorities[_statKey] === 'number')
			return stats.qolStatPriorities[_statKey];
		return 0;
	}

	function saveBrotherStatPriority(_dataSource, _brother, _statKey, _prio)
	{
		if (!_dataSource || !_brother)
			return;

		var val = _prio > 0 ? 1 : (_prio < 0 ? -1 : 0);
		var stats = _brother[CharacterScreenIdentifier.Entity.Stats];
		if (stats)
		{
			if (!stats.qolStatPriorities)
				stats.qolStatPriorities = {};
			stats.qolStatPriorities[_statKey] = val;
		}

		if (_dataSource.mSQHandle !== null && _brother.id !== undefined)
		{
			SQ.call(_dataSource.mSQHandle, 'QoL_onSetStatPriority', [_brother.id, _statKey, val]);
		}
	}

	function createPriorityArrowElement(_extraClass)
	{
		var cls = 'qol-stat-prio-arrow';
		if (_extraClass)
			cls += ' ' + _extraClass;
		var el = $('<div class="' + cls + '"><span class="qol-arrow-outer"/><span class="qol-arrow-inner"/></div>');
		el.hide();
		return el;
	}

	function applyPriorityArrowVisual(_arrowEl, _prio)
	{
		if (!_arrowEl || _arrowEl.length === 0)
			return;

		_arrowEl.removeClass('qol-prio-up qol-prio-down');
		if (_prio > 0)
		{
			_arrowEl.addClass('qol-prio-up');
			_arrowEl.show();
		}
		else if (_prio < 0)
		{
			_arrowEl.addClass('qol-prio-down');
			_arrowEl.show();
		}
		else
		{
			_arrowEl.hide();
		}
	}

	// =========================================================================
	// 1. QoL Build Notes Module (replaces former Skills slot in Left Panel)
	// =========================================================================
	var QoL_BuildNotesModule = function (_parent, _dataSource)
	{
		this.mParent = _parent;
		this.mDataSource = _dataSource;
		this.mContainer = null;
		this.mTextarea = null;
		this.mCurrentBrother = null;
		this.mCurrentBrotherId = null;
		this.mIsFocused = false;
		this.mLockedPopup = false;
		this.mSaveTimer = null;

		this.registerDatasourceListener();
	};

	QoL_BuildNotesModule.prototype.registerDatasourceListener = function ()
	{
		this.mDataSource.addListener(CharacterScreenDatasourceIdentifier.Brother.Updated, jQuery.proxy(this.onBrotherUpdated, this));
		this.mDataSource.addListener(CharacterScreenDatasourceIdentifier.Brother.Selected, jQuery.proxy(this.onBrotherSelected, this));
	};

	QoL_BuildNotesModule.prototype.createDIV = function (_parentDiv)
	{
		var self = this;

		this.mContainer = $('<div class="qol-build-notes-module"/>');
		_parentDiv.append(this.mContainer);

		this.mTextarea = $('<textarea class="qol-build-notes-input text-font-small font-color-brother-name" maxlength="500" placeholder="Build notes..." spellcheck="false"></textarea>');
		this.mContainer.append(this.mTextarea);

		this.mTextarea.on('focus.qolNotes', function ()
		{
			self.mIsFocused = true;
			self.mContainer.addClass('qol-notes-focused');
			if (!self.mDataSource.mIsPopupOpen)
			{
				self.mLockedPopup = true;
				self.mDataSource.notifyBackendPopupDialogIsVisible(true);
			}
		});

		this.mTextarea.on('blur.qolNotes', function ()
		{
			self.mIsFocused = false;
			self.mContainer.removeClass('qol-notes-focused');
			self.flushSave();
			self.releasePopupLock();
		});

		this.mTextarea.on('keydown.qolNotes', function (_event)
		{
			var code = _event.which || _event.keyCode;
			_event.stopPropagation();
			if (code === 27)
			{
				_event.preventDefault();
				self.mTextarea.blur();
			}
		});

		this.mTextarea.on('keyup.qolNotes', function (_event)
		{
			_event.stopPropagation();
		});

		this.mTextarea.on('input.qolNotes', function ()
		{
			self.onNotesEdited();
		});

		QoLCollection.ActiveBuildNotesModule = this;
	};

	QoL_BuildNotesModule.prototype.releasePopupLock = function ()
	{
		if (this.mLockedPopup)
		{
			this.mLockedPopup = false;
			this.mDataSource.notifyBackendPopupDialogIsVisible(false);
		}
	};

	QoL_BuildNotesModule.prototype.clearSaveTimer = function ()
	{
		if (this.mSaveTimer !== null)
		{
			clearTimeout(this.mSaveTimer);
			this.mSaveTimer = null;
		}
	};

	QoL_BuildNotesModule.prototype.onNotesEdited = function ()
	{
		if (!this.mTextarea || !this.mCurrentBrother)
			return;

		var text = this.mTextarea.val();
		if (text.length > 500)
		{
			text = text.substring(0, 500);
			this.mTextarea.val(text);
		}

		var ch = this.mCurrentBrother[CharacterScreenIdentifier.Entity.Character.Key];
		if (ch)
			ch.qolBuildNotes = text;

		var self = this;
		this.clearSaveTimer();
		this.mSaveTimer = setTimeout(function ()
		{
			self.mSaveTimer = null;
			self.flushSave();
		}, 300);
	};

	QoL_BuildNotesModule.prototype.flushSave = function ()
	{
		this.clearSaveTimer();
		if (!this.mTextarea || !this.mCurrentBrother)
			return;

		saveBrotherBuildNotes(this.mDataSource, this.mCurrentBrother, this.mTextarea.val());
	};

	QoL_BuildNotesModule.prototype.syncFromBrother = function (_brother)
	{
		if (!this.mTextarea || !_brother)
			return;

		var newId = _brother[CharacterScreenIdentifier.Entity.Id];
		if (this.mCurrentBrotherId !== null && this.mCurrentBrotherId !== newId && this.mIsFocused)
		{
			this.flushSave();
			this.mTextarea.blur();
		}

		this.mCurrentBrother = _brother;
		this.mCurrentBrotherId = newId;

		if (!this.mIsFocused)
		{
			this.mTextarea.val(getBrotherBuildNotes(_brother));
		}
	};

	QoL_BuildNotesModule.prototype.setTextExternal = function (_brotherId, _text)
	{
		if (this.mTextarea && this.mCurrentBrotherId === _brotherId && !this.mIsFocused)
		{
			this.mTextarea.val(_text);
		}
	};

	QoL_BuildNotesModule.prototype.onBrotherSelected = function (_dataSource, _brother)
	{
		if (_brother !== null && CharacterScreenIdentifier.Entity.Id in _brother)
		{
			this.syncFromBrother(_brother);
		}
	};

	QoL_BuildNotesModule.prototype.onBrotherUpdated = function (_dataSource, _brother)
	{
		if (_brother !== null && this.mDataSource.isSelectedBrother(_brother))
		{
			this.syncFromBrother(_brother);
		}
	};

	QoL_BuildNotesModule.prototype.onScreenHidden = function ()
	{
		if (this.mIsFocused && this.mTextarea)
		{
			this.mTextarea.blur();
		}
		else
		{
			this.flushSave();
			this.releasePopupLock();
		}
	};

	QoL_BuildNotesModule.prototype.destroyDIV = function ()
	{
		this.clearSaveTimer();
		this.releasePopupLock();

		if (QoLCollection.ActiveBuildNotesModule === this)
			QoLCollection.ActiveBuildNotesModule = null;

		if (this.mTextarea !== null)
		{
			this.mTextarea.off('.qolNotes');
			this.mTextarea.remove();
			this.mTextarea = null;
		}
		if (this.mContainer !== null)
		{
			this.mContainer.empty();
			this.mContainer.remove();
			this.mContainer = null;
		}
		this.mCurrentBrother = null;
		this.mCurrentBrotherId = null;
		this.mIsFocused = false;
	};

	QoL_BuildNotesModule.prototype.register = function (_parentDiv)
	{
		if (this.mContainer !== null || !_parentDiv)
			return;
		this.createDIV(_parentDiv);
	};

	QoL_BuildNotesModule.prototype.unregister = function ()
	{
		if (this.mContainer === null)
			return;
		this.destroyDIV();
	};

	// =========================================================================
	// 2. Wider Roster UI & Vertical Skills/Traits Column
	// =========================================================================
	if (typeof CharacterScreen !== 'undefined' && CharacterScreen.prototype)
	{
		var origCharScreenCreateDIV = CharacterScreen.prototype.createDIV;
		CharacterScreen.prototype.createDIV = function (_parentDiv)
		{
			origCharScreenCreateDIV.call(this, _parentDiv);

			if (this.mCharacterScreenStatuetes && this.mCharacterScreenStatuetes.length > 0)
			{
				this.mCharacterScreenStatuetes.addClass('qol-roster-expanded');
				this.mQoLBgLeft = $('<div class="qol-bg-slice qol-bg-left"/>');
				this.mQoLBgMiddle = $('<div class="qol-bg-slice qol-bg-middle"/>');
				this.mQoLBgRight = $('<div class="qol-bg-slice qol-bg-right"/>');
				this.mCharacterScreenStatuetes.prepend(this.mQoLBgRight);
				this.mCharacterScreenStatuetes.prepend(this.mQoLBgMiddle);
				this.mCharacterScreenStatuetes.prepend(this.mQoLBgLeft);

				// Re-run vanilla's narrow-viewport horizontal centering for the wider 148.1rem frame
				var parentWidth = this.mContainer.width();
				var statuetesWidth = this.mCharacterScreenStatuetes.width();
				if (statuetesWidth > parentWidth)
				{
					var marginLeft = (parentWidth - (statuetesWidth + 32)) / 2;
					this.mCharacterScreenStatuetes.css({ 'left': marginLeft, 'margin-left': 0, 'margin-right': 0 });
				}
			}

			if (this.mCharacterScreen && this.mCharacterScreen.length > 0)
			{
				this.mQoLMiddleContentContainer = $('<div class="qol-middle-content-container"/>');
				if (this.mLeftContentContainer && this.mLeftContentContainer.length > 0)
					this.mLeftContentContainer.after(this.mQoLMiddleContentContainer);
				else
					this.mCharacterScreen.append(this.mQoLMiddleContentContainer);
			}
		};

		var origCharScreenDestroyDIV = CharacterScreen.prototype.destroyDIV;
		CharacterScreen.prototype.destroyDIV = function ()
		{
			if (this.mQoLMiddleContentContainer)
			{
				this.mQoLMiddleContentContainer.empty();
				this.mQoLMiddleContentContainer.remove();
				this.mQoLMiddleContentContainer = null;
			}
			this.mQoLBgLeft = null;
			this.mQoLBgMiddle = null;
			this.mQoLBgRight = null;
			origCharScreenDestroyDIV.call(this);
		};

		if (typeof CharacterScreen.prototype.show === 'function')
		{
			var origCharScreenShow = CharacterScreen.prototype.show;
			CharacterScreen.prototype.show = function (_data)
			{
				origCharScreenShow.call(this, _data);
				if (QoLCollection.ActiveStatsModule)
				{
					QoLCollection.ActiveStatsModule.qolUpdateProjectedStatsDisplay();
				}
			};
		}

		if (typeof CharacterScreen.prototype.hide === 'function')
		{
			var origCharScreenHide = CharacterScreen.prototype.hide;
			CharacterScreen.prototype.hide = function ()
			{
				if (QoLCollection.ActiveBuildNotesModule)
				{
					QoLCollection.ActiveBuildNotesModule.onScreenHidden();
				}
				origCharScreenHide.call(this);
			};
		}

		CharacterScreen.prototype.QoL_toggleStashPerksView = function ()
		{
			if (!this.mRightPanelModule || !this.mRightPanelModule.mHeaderModule)
				return;

			if (this.mDataSource && this.mDataSource.mIsPopupOpen)
				return;
			if (QoLCollection.ActiveBuildNotesModule && QoLCollection.ActiveBuildNotesModule.mIsFocused)
				return;

			var header = this.mRightPanelModule.mHeaderModule;
			var perksBtn = header.mSwitchToPerksButton;
			var invBtn = header.mSwitchToInventoryButton;
			if (!perksBtn || !invBtn)
				return;

			var perksActive = perksBtn.hasClass('is-selected')
				|| (this.mRightPanelModule.mPerksModule && this.mRightPanelModule.mPerksModule.mContainer && !this.mRightPanelModule.mPerksModule.mContainer.hasClass('display-none'));

			if (perksActive)
			{
				header.selectInventoryPanel();
			}
			else
			{
				header.selectPerksPanel();
			}
		};
	}

	if (typeof CharacterScreenLeftPanelModule !== 'undefined' && CharacterScreenLeftPanelModule.prototype)
	{
		var origLeftCreateModules = CharacterScreenLeftPanelModule.prototype.createModules;
		CharacterScreenLeftPanelModule.prototype.createModules = function ()
		{
			origLeftCreateModules.call(this);
			this.mQoLBuildNotesModule = new QoL_BuildNotesModule(this, this.mDataSource);
		};

		var origLeftRegisterModules = CharacterScreenLeftPanelModule.prototype.registerModules;
		CharacterScreenLeftPanelModule.prototype.registerModules = function ()
		{
			if (this.mParent && this.mParent.mQoLMiddleContentContainer && this.mQoLBuildNotesModule)
			{
				this.mCharacterPanelHeaderModule.register(this.mContainer);
				this.mPaperdollModule.register(this.mContainer);
				this.mQoLBuildNotesModule.register(this.mContainer);
				this.mStatsModule.register(this.mContainer);
				this.mSkillsModule.register(this.mParent.mQoLMiddleContentContainer);
			}
			else
			{
				origLeftRegisterModules.call(this);
			}
		};

		var origLeftUnregisterModules = CharacterScreenLeftPanelModule.prototype.unregisterModules;
		CharacterScreenLeftPanelModule.prototype.unregisterModules = function ()
		{
			if (this.mQoLBuildNotesModule)
			{
				this.mQoLBuildNotesModule.unregister();
			}
			origLeftUnregisterModules.call(this);
		};
	}

	if (typeof CharacterScreenSkillsModule !== 'undefined' && CharacterScreenSkillsModule.prototype)
	{
		var origSkillsCreateDIV = CharacterScreenSkillsModule.prototype.createDIV;
		CharacterScreenSkillsModule.prototype.createDIV = function (_parentDiv)
		{
			origSkillsCreateDIV.call(this, _parentDiv);

			if (this.mActiveSkillsRow)
				this.mActiveSkillsRow.addClass('qol-active-skills-row');
			if (this.mPassiveSkillsRow)
				this.mPassiveSkillsRow.addClass('qol-passive-skills-row');
			if (this.mStatusEffectsRow)
				this.mStatusEffectsRow.addClass('qol-status-effects-row');

			if (this.mActiveSkillsRow && this.mActiveSkillsRow.length > 0)
			{
				this.mQoLSkillsSpacer = $('<div class="qol-skills-spacer"/>');
				this.mActiveSkillsRow.after(this.mQoLSkillsSpacer);
			}
		};

		var origSkillsDestroyDIV = CharacterScreenSkillsModule.prototype.destroyDIV;
		CharacterScreenSkillsModule.prototype.destroyDIV = function ()
		{
			if (this.mQoLSkillsSpacer)
			{
				this.mQoLSkillsSpacer.remove();
				this.mQoLSkillsSpacer = null;
			}
			origSkillsDestroyDIV.call(this);
		};

		var origSkillsOnBrotherSelected = CharacterScreenSkillsModule.prototype.onBrotherSelected;
		CharacterScreenSkillsModule.prototype.onBrotherSelected = function (_dataSource, _brother)
		{
			origSkillsOnBrotherSelected.call(this, _dataSource, _brother);

			var rows = [this.mActiveSkillsRow, this.mPassiveSkillsRow, this.mStatusEffectsRow];
			for (var i = 0; i < rows.length; ++i)
			{
				if (rows[i])
				{
					if (rows[i].children().length > 0)
						rows[i].addClass('qol-has-skills');
					else
						rows[i].removeClass('qol-has-skills');
				}
			}

			if (this.mListContainer && this.mListContainer.length > 0)
			{
				this.mListContainer.trigger('update', true);
			}
		};
	}

	// =========================================================================
	// 3. Stat Priority Arrows & Endgame Potential on CharacterScreenStatsModule
	// =========================================================================
	if (typeof CharacterScreenStatsModule !== 'undefined' && CharacterScreenStatsModule.prototype)
	{
		CharacterScreenStatsModule.prototype.mQoLProjectedToggleContainer = null;
		CharacterScreenStatsModule.prototype.mQoLProjectedToggleCheckbox = null;
		CharacterScreenStatsModule.prototype.mQoLLastStatsData = null;
		CharacterScreenStatsModule.prototype.mQoLProjByBrotherId = null;
		CharacterScreenStatsModule.prototype.mQoLLastProjBrotherId = null;
		CharacterScreenStatsModule.prototype.mQoLLastValidProjData = null;
		CharacterScreenStatsModule.prototype.mQoLHasOwnProjToggle = false;

		CharacterScreenStatsModule.prototype.qolExtractProjectedData = function (_data)
		{
			if (!_data)
				return null;

			var extracted = null;
			for (var i = 0; i < LEVELABLE_STATS.length; ++i)
			{
				var key = LEVELABLE_STATS[i].projKey;
				if (_data[key] !== undefined && _data[key] !== null)
				{
					if (extracted === null)
						extracted = {};
					extracted[key] = _data[key];
				}
			}
			return extracted;
		};

		CharacterScreenStatsModule.prototype.qolEnsureProjectedRows = function ()
		{
			if (!this.mQoLHasOwnProjToggle || (!this.mMiddleStatsRows && !this.mLeftStatsRows))
				return;

			for (var i = 0; i < LEVELABLE_STATS.length; ++i)
			{
				var entry = LEVELABLE_STATS[i];
				var rowObj = findStatsRow(this, entry);
				if (!rowObj || !rowObj.Progressbar || rowObj.Progressbar.length === 0)
					continue;

				var pb = rowObj.Progressbar;
				var pbParent = pb.parent();
				if (!pbParent || pbParent.length === 0)
					continue;

				pbParent.addClass('qol-proj-row');
				pb.addClass('qol-proj-bar');

				var labelEl = rowObj._qolProjLabel;
				if (!labelEl || labelEl.length === 0 || labelEl.parent()[0] !== pbParent[0])
				{
					labelEl = pbParent.children('.qol-projected-stat-value:first');
					if (labelEl.length === 0)
					{
						labelEl = $('<div class="qol-projected-stat-value text-font-normal"/>');
						pbParent.append(labelEl);
					}
					rowObj._qolProjLabel = labelEl;
					rowObj._qolLastProjText = null;
					rowObj._qolHasProjValue = false;
				}
			}
		};

		CharacterScreenStatsModule.prototype.qolOnEndgamePotentialToggled = function (_checked)
		{
			QoLCollection.ShowEndgamePotential = !!_checked;
			this.qolUpdateProjectedStatsDisplay();
		};

		CharacterScreenStatsModule.prototype.qolUpdateProjectedStatsDisplay = function ()
		{
			if (!this.mQoLHasOwnProjToggle || (!this.mMiddleStatsRows && !this.mLeftStatsRows))
				return;

			this.qolEnsureProjectedRows();

			var show = !!QoLCollection.ShowEndgamePotential;
			if (this.mContainer && this.mContainer.length > 0)
			{
				this.mContainer.toggleClass('qol-show-projected', show);
			}

			var selectedBro = (this.mDataSource && typeof this.mDataSource.getSelectedBrother === 'function')
				? this.mDataSource.getSelectedBrother()
				: null;
			var broId = (selectedBro && CharacterScreenIdentifier.Entity.Id in selectedBro)
				? selectedBro[CharacterScreenIdentifier.Entity.Id]
				: null;

			var projData = this.qolExtractProjectedData(this.mQoLLastStatsData);
			if (projData !== null)
			{
				if (!this.mQoLProjByBrotherId)
					this.mQoLProjByBrotherId = {};
				if (broId !== null)
					this.mQoLProjByBrotherId[broId] = projData;
				this.mQoLLastProjBrotherId = broId;
				this.mQoLLastValidProjData = projData;
			}
			else if (broId !== null && this.mQoLProjByBrotherId && this.mQoLProjByBrotherId[broId])
			{
				// Preserve cached projected stats across transient/partial equip or preview updates
				projData = this.mQoLProjByBrotherId[broId];
			}
			else if (this.mQoLLastValidProjData !== null && (broId === null || broId === this.mQoLLastProjBrotherId))
			{
				projData = this.mQoLLastValidProjData;
			}

			for (var i = 0; i < LEVELABLE_STATS.length; ++i)
			{
				var entry = LEVELABLE_STATS[i];
				var rowObj = findStatsRow(this, entry);
				if (!rowObj || !rowObj._qolProjLabel || rowObj._qolProjLabel.length === 0)
					continue;

				var labelEl = rowObj._qolProjLabel;
				var hasVal = (projData !== null && projData[entry.projKey] !== undefined && projData[entry.projKey] !== null);
				if (hasVal)
				{
					var nextText = '' + projData[entry.projKey];
					if (rowObj._qolLastProjText !== nextText)
					{
						rowObj._qolLastProjText = nextText;
						if (labelEl[0])
							labelEl[0].textContent = nextText;
						else
							labelEl.text(nextText);
					}
					if (!rowObj._qolHasProjValue)
					{
						rowObj._qolHasProjValue = true;
						labelEl.addClass('qol-has-value');
					}
				}
				else if (rowObj._qolHasProjValue)
				{
					rowObj._qolHasProjValue = false;
					rowObj._qolLastProjText = null;
					labelEl.removeClass('qol-has-value');
				}
			}
		};

		CharacterScreenStatsModule.prototype.qolRefreshStatPriorityArrows = function (_statsData)
		{
			if (!_statsData || _statsData.qolStatPriorities === undefined)
				return;

			var prios = _statsData.qolStatPriorities;
			for (var i = 0; i < LEVELABLE_STATS.length; ++i)
			{
				var entry = LEVELABLE_STATS[i];
				var rowObj = findStatsRow(this, entry);
				if (!rowObj || !rowObj._qolPrioArrow)
					continue;

				var p = (prios && typeof prios[entry.rowKey] === 'number') ? prios[entry.rowKey] : 0;
				if (rowObj._qolLastPrio !== p)
				{
					rowObj._qolLastPrio = p;
					applyPriorityArrowVisual(rowObj._qolPrioArrow, p);
				}
			}
		};

		CharacterScreenStatsModule.prototype.qolSyncSinglePriorityArrow = function (_statKey, _prio)
		{
			for (var i = 0; i < LEVELABLE_STATS.length; ++i)
			{
				if (LEVELABLE_STATS[i].rowKey === _statKey)
				{
					var rowObj = findStatsRow(this, LEVELABLE_STATS[i]);
					if (rowObj && rowObj._qolPrioArrow)
					{
						rowObj._qolLastPrio = _prio;
						applyPriorityArrowVisual(rowObj._qolPrioArrow, _prio);
					}
					break;
				}
			}
		};

		var origStatsCreateDIV = CharacterScreenStatsModule.prototype.createDIV;
		CharacterScreenStatsModule.prototype.createDIV = function (_parentDiv)
		{
			origStatsCreateDIV.call(this, _parentDiv);
			QoLCollection.ActiveStatsModule = this;

			var self = this;

			// Attach left/right click priority arrows to the 8 levelable stat icons
			for (var i = 0; i < LEVELABLE_STATS.length; ++i)
			{
				(function (entry)
				{
					var rowObj = findStatsRow(self, entry);
					if (!rowObj || !rowObj.Row || rowObj.Row.length === 0)
						return;

					var iconCol = rowObj.Row.find('.l-stats-row-icon-column:first');
					if (iconCol.length === 0)
						return;

					iconCol.addClass('qol-levelable-stat-icon');
					rowObj._qolPrioArrow = createPriorityArrowElement('qol-stats-prio-arrow');
					iconCol.append(rowObj._qolPrioArrow);

					iconCol.on('mousedown.qolPrio', function (_event)
					{
						if (_event.which !== 1 && _event.which !== 3)
							return;

						_event.preventDefault();
						_event.stopPropagation();

						var bro = self.mDataSource ? self.mDataSource.getSelectedBrother() : null;
						if (!bro)
							return;

						var cur = getBrotherStatPriority(bro, entry.rowKey);
						var next;
						if (_event.which === 1)
							next = (cur === 1) ? 0 : 1;
						else
							next = (cur === -1) ? 0 : -1;

						saveBrotherStatPriority(self.mDataSource, bro, entry.rowKey, next);
						applyPriorityArrowVisual(rowObj._qolPrioArrow, next);
					});

					iconCol.on('contextmenu.qolPrio', function (_event)
					{
						_event.preventDefault();
						_event.stopPropagation();
						return false;
					});
				})(LEVELABLE_STATS[i]);
			}

			// Inject the Endgame Potential checkbox unless Balanced Backgrounds already injected one
			var host = this.mContainer || _parentDiv;
			if (!host || host.length === 0)
				return;

			if (host.find('.bb-projected-toggle-container').length > 0 || this.mBBProjectedToggleContainer)
			{
				this.mQoLHasOwnProjToggle = false;
				return;
			}

			this.mQoLHasOwnProjToggle = true;

			if (host.css('position') === 'static')
				host.css('position', 'relative');

			host.addClass('qol-stats-module-host qol-allow-overflow');
			if (host.parent().length > 0)
			{
				host.parent().addClass('qol-allow-overflow');
				if (host.parent().parent().length > 0)
					host.parent().parent().addClass('qol-allow-overflow');
			}

			this.mQoLProjectedToggleContainer = $('<div class="qol-projected-toggle-container"/>');
			this.mQoLProjectedToggleCheckbox = $('<input type="checkbox" class="qol-projected-toggle-checkbox" id="cb-qol-endgame-potential"/>');
			if (QoLCollection.ShowEndgamePotential)
			{
				this.mQoLProjectedToggleCheckbox.prop('checked', true);
			}
			var label = $('<label class="text-font-normal font-color-subtitle qol-projected-toggle-label" for="cb-qol-endgame-potential">Endgame Potential</label>');

			this.mQoLProjectedToggleContainer.append(this.mQoLProjectedToggleCheckbox);
			this.mQoLProjectedToggleContainer.append(label);
			host.append(this.mQoLProjectedToggleContainer);

			if (typeof this.mQoLProjectedToggleCheckbox.iCheck === 'function')
			{
				this.mQoLProjectedToggleCheckbox.iCheck({
					checkboxClass: 'icheckbox_flat-orange',
					radioClass: 'iradio_flat-orange',
					increaseArea: '30%'
				});

				this.mQoLProjectedToggleCheckbox.on('ifChecked ifUnchecked', null, this, function (_event)
				{
					self.qolOnEndgamePotentialToggled(_event.type === 'ifChecked');
				});
			}
			else
			{
				this.mQoLProjectedToggleCheckbox.on('change', function ()
				{
					self.qolOnEndgamePotentialToggled(self.mQoLProjectedToggleCheckbox.prop('checked') === true);
				});
			}

			if (typeof this.mQoLProjectedToggleContainer.bindTooltip === 'function')
			{
				this.mQoLProjectedToggleContainer.bindTooltip({
					contentType: 'ui-element',
					elementId: 'character-screen.stats-module.QoLEndgamePotentialCheckbox'
				});
			}

			this.mQoLProjByBrotherId = {};
			this.mQoLLastProjBrotherId = null;
			this.mQoLLastValidProjData = null;
			this.qolEnsureProjectedRows();
			if (this.mContainer && this.mContainer.length > 0)
			{
				this.mContainer.toggleClass('qol-show-projected', !!QoLCollection.ShowEndgamePotential);
			}
		};

		var origStatsSetProgressbarValues = CharacterScreenStatsModule.prototype.setProgressbarValues;
		CharacterScreenStatsModule.prototype.setProgressbarValues = function (_data)
		{
			this.mQoLLastStatsData = _data;
			origStatsSetProgressbarValues.call(this, _data);
			this.qolRefreshStatPriorityArrows(_data);
			this.qolUpdateProjectedStatsDisplay();
		};

		if (typeof CharacterScreenStatsModule.prototype.show === 'function')
		{
			var origStatsShow = CharacterScreenStatsModule.prototype.show;
			CharacterScreenStatsModule.prototype.show = function ()
			{
				origStatsShow.call(this);
				this.qolUpdateProjectedStatsDisplay();
			};
		}

		if (typeof CharacterScreenStatsModule.prototype.destroyDIV === 'function')
		{
			var origStatsDestroyDIV = CharacterScreenStatsModule.prototype.destroyDIV;
			CharacterScreenStatsModule.prototype.destroyDIV = function ()
			{
				if (QoLCollection.ActiveStatsModule === this)
					QoLCollection.ActiveStatsModule = null;

				for (var i = 0; i < LEVELABLE_STATS.length; ++i)
				{
					var rowObj = findStatsRow(this, LEVELABLE_STATS[i]);
					if (rowObj)
					{
						if (rowObj.Row)
							rowObj.Row.find('.l-stats-row-icon-column').off('.qolPrio');
						rowObj._qolPrioArrow = null;
						rowObj._qolLastPrio = null;
						rowObj._qolProjLabel = null;
						rowObj._qolLastProjText = null;
						rowObj._qolHasProjValue = false;
					}
				}

				if (this.mQoLProjectedToggleContainer !== null)
				{
					if (typeof this.mQoLProjectedToggleContainer.unbindTooltip === 'function')
						this.mQoLProjectedToggleContainer.unbindTooltip();
					this.mQoLProjectedToggleContainer.remove();
					this.mQoLProjectedToggleContainer = null;
				}
				this.mQoLProjectedToggleCheckbox = null;
				this.mQoLLastStatsData = null;
				this.mQoLProjByBrotherId = null;
				this.mQoLLastProjBrotherId = null;
				this.mQoLLastValidProjData = null;
				this.mQoLHasOwnProjToggle = false;

				origStatsDestroyDIV.call(this);
			};
		}
	}

	// =========================================================================
	// 4. Level Up Dialog: Stat Priority Arrows & Brown Build Notes Panel Below
	// =========================================================================
	if (typeof CharacterScreenLeftPanelHeaderModule !== 'undefined' && CharacterScreenLeftPanelHeaderModule.prototype)
	{
		var origCreateLevelUpRow = CharacterScreenLeftPanelHeaderModule.prototype.createLevelUpDialogContentRow;
		CharacterScreenLeftPanelHeaderModule.prototype.createLevelUpDialogContentRow = function (_definitions, _parentDiv, _data, _stats)
		{
			origCreateLevelUpRow.call(this, _definitions, _parentDiv, _data, _stats);

			var self = this;
			var rows = _parentDiv.children('.row');
			var idx = 0;
			var prios = (_stats && _stats.qolStatPriorities) ? _stats.qolStatPriorities : null;

			$.each(_definitions, function (_key, _value)
			{
				var rowEl = rows.eq(idx);
				idx++;
				if (!rowEl || rowEl.length === 0)
					return;

				var arrowEl = createPriorityArrowElement('qol-levelup-prio-arrow');
				rowEl.append(arrowEl);

				var prio = (prios && typeof prios[_key] === 'number') ? prios[_key] : 0;
				applyPriorityArrowVisual(arrowEl, prio);

				// Also allow left/right-clicking the stat icon right in the Level Up popup
				var statImg = rowEl.children('img:not(.talent):first');
				if (statImg.length > 0)
				{
					statImg.addClass('qol-levelup-stat-icon');
					statImg.on('mousedown.qolLevelUpPrio', function (_event)
					{
						if (_event.which !== 1 && _event.which !== 3)
							return;

						_event.preventDefault();
						_event.stopPropagation();

						var bro = self.mDataSource ? self.mDataSource.getSelectedBrother() : null;
						if (!bro)
							return;

						var cur = getBrotherStatPriority(bro, _key);
						var next = (_event.which === 1) ? (cur === 1 ? 0 : 1) : (cur === -1 ? 0 : -1);

						saveBrotherStatPriority(self.mDataSource, bro, _key, next);
						applyPriorityArrowVisual(arrowEl, next);

						if (QoLCollection.ActiveStatsModule)
						{
							QoLCollection.ActiveStatsModule.qolSyncSinglePriorityArrow(_key, next);
						}
					});

					statImg.on('contextmenu.qolLevelUpPrio', function (_event)
					{
						_event.preventDefault();
						_event.stopPropagation();
						return false;
					});
				}
			});
		};

		var origCreateLevelUpContent = CharacterScreenLeftPanelHeaderModule.prototype.createLevelUpDialogContent;
		CharacterScreenLeftPanelHeaderModule.prototype.createLevelUpDialogContent = function ()
		{
			// Ensure any in-progress build note edits are flushed before opening Level Up
			if (QoLCollection.ActiveBuildNotesModule)
			{
				QoLCollection.ActiveBuildNotesModule.flushSave();
			}

			var result = origCreateLevelUpContent.call(this);

			if (this.mCurrentPopupDialog && this.mCurrentPopupDialog.length > 0)
			{
				var self = this;
				var brother = this.mDataSource ? this.mDataSource.getSelectedBrother() : null;
				var notesText = getBrotherBuildNotes(brother);

				this.mCurrentPopupDialog.children('.qol-levelup-notes-panel').remove();

				var notesPanel = $('<div class="qol-levelup-notes-panel"/>');
				var notesHeader = $('<div class="qol-levelup-notes-header title-font-small font-bold font-color-title">Build Notes</div>');
				var notesInput = $('<textarea class="qol-levelup-notes-input text-font-small font-color-brother-name" maxlength="500" placeholder="No build notes..." spellcheck="false"></textarea>');
				notesInput.val(notesText);

				var saveTimer = null;
				var commitLevelUpNotes = function ()
				{
					if (saveTimer !== null)
					{
						clearTimeout(saveTimer);
						saveTimer = null;
					}
					if (!brother)
						return;

					var val = notesInput.val();
					if (val.length > 500)
					{
						val = val.substring(0, 500);
						notesInput.val(val);
					}
					saveBrotherBuildNotes(self.mDataSource, brother, val);
					if (QoLCollection.ActiveBuildNotesModule)
					{
						QoLCollection.ActiveBuildNotesModule.setTextExternal(brother.id, val);
					}
				};

				notesInput.on('keydown.qolLevelUpNotes', function (_event)
				{
					var code = _event.which || _event.keyCode;
					_event.stopPropagation();
					if (code === 27)
					{
						_event.preventDefault();
						notesInput.blur();
					}
				});

				notesInput.on('keyup.qolLevelUpNotes', function (_event)
				{
					_event.stopPropagation();
				});

				notesInput.on('input.qolLevelUpNotes', function ()
				{
					if (saveTimer !== null)
						clearTimeout(saveTimer);
					saveTimer = setTimeout(commitLevelUpNotes, 250);
				});

				notesInput.on('blur.qolLevelUpNotes', commitLevelUpNotes);

				notesPanel.append(notesHeader);
				notesPanel.append(notesInput);
				this.mCurrentPopupDialog.append(notesPanel);
			}

			return result;
		};
	}
})();
