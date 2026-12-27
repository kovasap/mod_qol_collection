"use strict";

QoLCollection.Hooks.TacticalScreen_createDIV = TacticalScreen.prototype.createDIV;
TacticalScreen.prototype.createDIV = function( _parentDiv )
{
	QoLCollection.Hooks.TacticalScreen_createDIV.call(this, _parentDiv);

	var self = this;

	// Skill-bar target lists mount directly on .root-screen (z-index above .tooltip-screen)
	this.mQoL_ActionList = new QoL_ActionList({
		onListMouseEnter: function()
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListMouseEnter');
		},
		onListMouseLeave: function()
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListMouseLeave');
		},
		onRowHoverEnter: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListRowHoverEnter', _data);
		},
		onRowHoverLeave: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListRowHoverLeave', _data);
		},
		onRowClicked: function( _data )
		{
			if (self.mSQHandle !== null)
				SQ.call(self.mSQHandle, 'QoL_onActionListRowClicked', _data);
		}
	});
	this.mQoL_ActionList.create(this.mContainer);

	QoLCollection.ActiveTacticalScreen = this;

	this.mQoL_HitchanceOverlay = new QoL_HitchanceOverlay();
	this.mQoL_HitchanceOverlay.create(this.mContainer);

	this.mQoL_MoraleBars = new QoL_MoraleBars(function()
	{
		if (self.mSQHandle !== null)
			SQ.call(self.mSQHandle, 'QoL_requestMoraleBarsSync');
	});
	this.mQoL_MoraleBars.create(this.mContainer);

	this.mQoL_StatusVisuals = new QoL_StatusVisuals(function()
	{
		if (self.mSQHandle !== null)
			SQ.call(self.mSQHandle, 'QoL_requestStatusVisualsSync');
	});
	this.mQoL_StatusVisuals.create(this.mContainer);

	this.mQoL_StatusOverlay = new QoL_StatusOverlay();
	this.mQoL_StatusOverlay.create(this.mContainer);

	this.mQoL_FloatingDamage = new QoL_FloatingDamage();
	this.mQoL_FloatingDamage.create(this.mContainer);

	// Ensure Reforged's hit-chance overlay hook is attached even if rf_hitchance_overlay.js loaded after us
	QoLCollection.ensureRFHitchanceHook();
};

QoLCollection.Hooks.TacticalScreen_show = TacticalScreen.prototype.show;
TacticalScreen.prototype.show = function()
{
	QoLCollection.ensureRFHitchanceHook();
	QoLCollection.Hooks.TacticalScreen_show.call(this);

	if (this.mQoL_MoraleBars !== null && this.mQoL_MoraleBars !== undefined)
	{
		this.mQoL_MoraleBars.refreshCenter();
		this.mQoL_MoraleBars.applyAllTransforms();
	}
	if (this.mQoL_StatusVisuals !== null && this.mQoL_StatusVisuals !== undefined)
	{
		this.mQoL_StatusVisuals.refreshCenter();
		this.mQoL_StatusVisuals.applyAllTransforms();
	}
	if (this.mSQHandle !== null)
	{
		SQ.call(this.mSQHandle, 'QoL_requestMoraleBarsSync');
		SQ.call(this.mSQHandle, 'QoL_requestStatusVisualsSync');
	}
};

QoLCollection.Hooks.TacticalScreen_hide = TacticalScreen.prototype.hide;
TacticalScreen.prototype.hide = function()
{
	if (this.mQoL_ActionList !== null && this.mQoL_ActionList !== undefined)
		this.mQoL_ActionList.hide();
	if (this.mQoL_HitchanceOverlay !== null && this.mQoL_HitchanceOverlay !== undefined)
		this.mQoL_HitchanceOverlay.clear();
	if (this.mQoL_MoraleBars !== null && this.mQoL_MoraleBars !== undefined)
		this.mQoL_MoraleBars.clear();
	if (this.mQoL_StatusVisuals !== null && this.mQoL_StatusVisuals !== undefined)
		this.mQoL_StatusVisuals.clear();
	if (this.mQoL_StatusOverlay !== null && this.mQoL_StatusOverlay !== undefined)
		this.mQoL_StatusOverlay.clear();
	if (this.mQoL_FloatingDamage !== null && this.mQoL_FloatingDamage !== undefined)
		this.mQoL_FloatingDamage.clear();
	QoLCollection.CharacterRects = [];

	QoLCollection.Hooks.TacticalScreen_hide.call(this);
};

QoLCollection.Hooks.TacticalScreen_destroyDIV = TacticalScreen.prototype.destroyDIV;
TacticalScreen.prototype.destroyDIV = function()
{
	if (QoLCollection.ActiveTacticalScreen === this)
		QoLCollection.ActiveTacticalScreen = null;
	QoLCollection.CharacterRects = [];
	if (this.mQoL_ActionList !== null && this.mQoL_ActionList !== undefined)
	{
		this.mQoL_ActionList.destroy();
		this.mQoL_ActionList = null;
	}
	if (this.mQoL_HitchanceOverlay !== null && this.mQoL_HitchanceOverlay !== undefined)
	{
		this.mQoL_HitchanceOverlay.destroy();
		this.mQoL_HitchanceOverlay = null;
	}
	if (this.mQoL_MoraleBars !== null && this.mQoL_MoraleBars !== undefined)
	{
		this.mQoL_MoraleBars.destroy();
		this.mQoL_MoraleBars = null;
	}
	if (this.mQoL_StatusVisuals !== null && this.mQoL_StatusVisuals !== undefined)
	{
		this.mQoL_StatusVisuals.destroy();
		this.mQoL_StatusVisuals = null;
	}
	if (this.mQoL_StatusOverlay !== null && this.mQoL_StatusOverlay !== undefined)
	{
		this.mQoL_StatusOverlay.destroy();
		this.mQoL_StatusOverlay = null;
	}
	if (this.mQoL_FloatingDamage !== null && this.mQoL_FloatingDamage !== undefined)
	{
		this.mQoL_FloatingDamage.destroy();
		this.mQoL_FloatingDamage = null;
	}
	QoLCollection.Hooks.TacticalScreen_destroyDIV.call(this);
};

// Squirrel -> JS endpoints: Hit-Chance Overlay
TacticalScreen.prototype.QoL_setHitchanceLabels = function( _labels )
{
	if (this.mQoL_HitchanceOverlay !== null)
		this.mQoL_HitchanceOverlay.setLabels(_labels);
};

TacticalScreen.prototype.QoL_updateHitchancePositions = function( _positions )
{
	if (this.mQoL_HitchanceOverlay !== null)
		this.mQoL_HitchanceOverlay.updatePositions(_positions);
};

TacticalScreen.prototype.QoL_setHitchanceCursor = function( _pos )
{
	if (this.mQoL_HitchanceOverlay !== null)
		this.mQoL_HitchanceOverlay.updateCursor(_pos);
};

TacticalScreen.prototype.QoL_clearHitchanceLabels = function()
{
	if (this.mQoL_HitchanceOverlay !== null)
		this.mQoL_HitchanceOverlay.clear();
};

// Squirrel -> JS endpoint: Visible Character Rects (for docked tooltip avoidance)
TacticalScreen.prototype.QoL_setCharacterRects = function( _rects )
{
	QoLCollection.CharacterRects = jQuery.isArray(_rects) ? _rects : [];
	QoLCollection.repositionActiveTooltip();
};

// Squirrel -> JS endpoints: Tactical Status & Turn Order Overlay
TacticalScreen.prototype.QoL_setStatusOverlays = function( _entries )
{
	if (this.mQoL_StatusOverlay !== null)
		this.mQoL_StatusOverlay.setOverlays(_entries);
};

TacticalScreen.prototype.QoL_updateStatusOverlayPositions = function( _positions )
{
	if (this.mQoL_StatusOverlay !== null)
		this.mQoL_StatusOverlay.updatePositions(_positions);
};

TacticalScreen.prototype.QoL_clearStatusOverlays = function()
{
	if (this.mQoL_StatusOverlay !== null)
		this.mQoL_StatusOverlay.clear();
};

// Squirrel -> JS endpoints: Compact Morale-Flag Health & Armor Bars
TacticalScreen.prototype.QoL_setMoraleBars = function( _entries )
{
	if (this.mQoL_MoraleBars !== null)
		this.mQoL_MoraleBars.setEntries(_entries);
};

TacticalScreen.prototype.QoL_updateMoraleBarPositions = function( _positions )
{
	if (this.mQoL_MoraleBars !== null)
		this.mQoL_MoraleBars.updatePositions(_positions);
};

TacticalScreen.prototype.QoL_updateMoraleBarCamera = function( _cam )
{
	if (this.mQoL_MoraleBars !== null)
		this.mQoL_MoraleBars.updateCamera(_cam);
};

TacticalScreen.prototype.QoL_clearMoraleBars = function()
{
	if (this.mQoL_MoraleBars !== null)
		this.mQoL_MoraleBars.clear();
};

// Squirrel -> JS endpoints: Diegetic On-Character Status Visuals
TacticalScreen.prototype.QoL_setStatusVisuals = function( _entries )
{
	if (this.mQoL_StatusVisuals !== null)
		this.mQoL_StatusVisuals.setEntries(_entries);
};

TacticalScreen.prototype.QoL_updateStatusVisualsCamera = function( _cam )
{
	if (this.mQoL_StatusVisuals !== null)
		this.mQoL_StatusVisuals.updateCamera(_cam);
};

TacticalScreen.prototype.QoL_clearStatusVisuals = function()
{
	if (this.mQoL_StatusVisuals !== null)
		this.mQoL_StatusVisuals.clear();
};

// Unified Squirrel -> JS camera/actor position sync (batches MoraleBars + StatusVisuals into one IPC call)
TacticalScreen.prototype.QoL_syncOverlayCamera = function( _data )
{
	if (_data === null || _data === undefined)
		return;

	if (_data.bars !== null && _data.bars !== undefined && this.mQoL_MoraleBars !== null)
	{
		this.mQoL_MoraleBars.updateCamera({
			camX: _data.camX,
			camY: _data.camY,
			zoom: _data.zoom,
			level: _data.level,
			uiScale: _data.uiScale,
			offsetY: _data.bars.offsetY,
			turnFontScale: _data.bars.turnFontScale,
			moved: _data.bars.moved
		});
	}

	if (_data.statusVisuals !== null && _data.statusVisuals !== undefined && this.mQoL_StatusVisuals !== null)
	{
		this.mQoL_StatusVisuals.updateCamera({
			camX: _data.camX,
			camY: _data.camY,
			zoom: _data.zoom,
			level: _data.level,
			uiScale: _data.uiScale,
			moved: _data.statusVisuals.moved
		});
	}

	if (this.mQoL_FloatingDamage !== null && this.mQoL_FloatingDamage !== undefined)
	{
		this.mQoL_FloatingDamage.updateCamera({
			camX: _data.camX,
			camY: _data.camY,
			zoom: _data.zoom,
			level: _data.level,
			uiScale: _data.uiScale
		});
	}
};

// Squirrel -> JS endpoint: In-Battle Bag Quick-Swap Bar (left of character stats panel)
TacticalScreen.prototype.QoL_setBagSwapBar = function( _data )
{
	var tsb = this.mTurnSequenceBarModule;
	if (tsb !== null && tsb !== undefined && typeof tsb.QoL_renderBagSwapBar === 'function')
		tsb.QoL_renderBagSwapBar(_data);
};

// Squirrel -> JS endpoint: Dim unaffordable skills in skill bar during move preview
TacticalScreen.prototype.QoL_setMovePreviewSkills = function( _data )
{
	var tsb = this.mTurnSequenceBarModule;
	if (tsb === null || tsb === undefined || tsb.mSkillsContainer === null || tsb.mSkillsContainer === undefined)
		return;

	var active = (_data !== null && _data !== undefined && _data.active === true);
	var set = {};
	if (active && jQuery.isArray(_data.unaffordable))
	{
		for (var i = 0; i < _data.unaffordable.length; ++i)
			set[_data.unaffordable[i]] = true;
	}

	tsb.mSkillsContainer.find('.l-skill').each(function()
	{
		var el = $(this);
		var sid = el.data('qol-skill-id');
		var isDim = (active && sid !== undefined && set[sid] === true);
		el.toggleClass('qol-move-unaffordable', isDim);
	});
};

// Squirrel -> JS endpoints: Floating Damage % Numbers & Status Popups
TacticalScreen.prototype.QoL_spawnFloatingDamage = function( _data )
{
	if (this.mQoL_FloatingDamage !== null && this.mQoL_FloatingDamage !== undefined)
		this.mQoL_FloatingDamage.spawn(_data);
};

TacticalScreen.prototype.QoL_spawnFloatingStatus = function( _data )
{
	if (this.mQoL_FloatingDamage !== null && this.mQoL_FloatingDamage !== undefined)
		this.mQoL_FloatingDamage.spawnStatus(_data);
};

TacticalScreen.prototype.QoL_clearFloatingDamage = function()
{
	if (this.mQoL_FloatingDamage !== null && this.mQoL_FloatingDamage !== undefined)
		this.mQoL_FloatingDamage.clear();
};

// Squirrel -> JS endpoint: Compact Vertical HUD (Hide Bottom Turn Order Bar) & Left Toggle Column
TacticalScreen.prototype.QoL_setHudLayout = function( _data )
{
	if (_data === null || _data === undefined)
		return;

	var hideTurnBar = (_data.hideTurnBar === true);
	var suppressReforgedHC = (_data.suppressReforgedHC === true);
	var turnToggled = (_data.turnOrderToggled === true);
	var minimalMode = (_data.minimalMode === true);
	var turnText = turnToggled ? '1' : '0';

	QoLCollection.HideTurnOrderBar = hideTurnBar;

	if (this.mContainer !== null && this.mContainer !== undefined)
	{
		this.mContainer.toggleClass('qol-suppress-rf-hc', suppressReforgedHC);
	}

	var tsbModule = this.mTurnSequenceBarModule;
	if (tsbModule !== null && tsbModule !== undefined && tsbModule.mContainer !== null)
	{
		tsbModule.mContainer.toggleClass('qol-hide-turn-bar', hideTurnBar);

		if (typeof tsbModule.QoL_ensureToggleColumn === 'function')
			tsbModule.QoL_ensureToggleColumn();

		if (tsbModule.mQoL_TurnOrderBtn !== null && tsbModule.mQoL_TurnOrderBtn !== undefined)
		{
			tsbModule.mQoL_TurnOrderBtn.find('.label').text(turnText);
		}

		if (tsbModule.mQoL_MinimalBtn !== null && tsbModule.mQoL_MinimalBtn !== undefined)
		{
			if (typeof tsbModule.QoL_updateMinimalButtonSymbol === 'function')
				tsbModule.QoL_updateMinimalButtonSymbol(minimalMode);
		}

		if (tsbModule.mQoL_ToggleCol !== null && tsbModule.mQoL_ToggleCol !== undefined &&
			tsbModule.mEndTurnButtonContainer !== null && tsbModule.mEndTurnButtonContainer !== undefined &&
			!tsbModule.mEndTurnButtonContainer.hasClass('display-none') &&
			tsbModule.mQoL_ToggleCol.hasClass('display-none'))
		{
			tsbModule.mQoL_ToggleCol.removeClass('display-none').addClass('display-block').css('opacity', 1);
		}

		if (typeof tsbModule.QoL_relayoutSkills === 'function')
			tsbModule.QoL_relayoutSkills();
	}

	if (this.mQoL_ActionList !== null && this.mQoL_ActionList !== undefined)
	{
		this.mQoL_ActionList.setHorizontalMode(hideTurnBar);
		this.mQoL_ActionList.scheduleLayout();
	}
};

// Squirrel -> JS endpoints: Action List & Target Pie Chart
TacticalScreen.prototype.QoL_setActionList = function( _data )
{
	if (this.mQoL_ActionList !== null)
		this.mQoL_ActionList.setData(_data);
};

TacticalScreen.prototype.QoL_setActionListTargetFocus = function( _focus )
{
	if (this.mQoL_ActionList !== null)
		this.mQoL_ActionList.setTargetFocus(_focus);
};

TacticalScreen.prototype.QoL_hideActionList = function()
{
	if (this.mQoL_ActionList !== null)
		this.mQoL_ActionList.hide();
};

// Hook bottom Turn Sequence Bar skill icons to live-preview enemy hit/damage overlays
// on skill hover and keep skill-bar target columns aligned when skills rebuild.
if (typeof TacticalScreenTurnSequenceBarModule !== 'undefined')
{
	TacticalScreenTurnSequenceBarModule.prototype.QoL_updateMinimalButtonSymbol = function( _minimalMode )
	{
		if (this.mQoL_MinimalBtn === null || this.mQoL_MinimalBtn === undefined)
			return;

		var label = this.mQoL_MinimalBtn.find('.label');
		if (label.length === 0)
			return;

		var modeKey = _minimalMode ? 'min' : 'full';
		if (this.mQoL_MinimalBtnMode === modeKey)
			return;
		this.mQoL_MinimalBtnMode = modeKey;

		label.empty();
		if (_minimalMode)
		{
			label.text('!');
		}
		else
		{
			// Crisp vertical bar-pair SVG glyph built in SVG namespace for Coherent UI compatibility
			var ns = 'http://www.w3.org/2000/svg';
			var svg = document.createElementNS(ns, 'svg');
			svg.setAttribute('class', 'qol-bar-glyph');
			svg.setAttribute('viewBox', '0 0 24 24');
			svg.setAttribute('width', '20');
			svg.setAttribute('height', '20');
			var rects = [
				{ x: '5', y: '3', width: '4.5', height: '18', rx: '1.2' },
				{ x: '13.5', y: '3', width: '4.5', height: '8', rx: '1.2' },
				{ x: '13.5', y: '13', width: '4.5', height: '8', rx: '1.2' }
			];
			for (var i = 0; i < rects.length; ++i)
			{
				var r = document.createElementNS(ns, 'rect');
				r.setAttribute('x', rects[i].x);
				r.setAttribute('y', rects[i].y);
				r.setAttribute('width', rects[i].width);
				r.setAttribute('height', rects[i].height);
				r.setAttribute('rx', rects[i].rx);
				r.setAttribute('stroke', '#000000');
				r.setAttribute('stroke-width', '1.4');
				svg.appendChild(r);
			}
			label[0].appendChild(svg);
		}
	};

	TacticalScreenTurnSequenceBarModule.prototype.QoL_ensureToggleColumn = function()
	{
		if (this.mContainer === null || this.mContainer === undefined)
			return;
		if (this.mQoL_ToggleCol !== null && this.mQoL_ToggleCol !== undefined)
			return;

		var topContainer = this.mContainer.find('.right-container .top-container:first');
		if (topContainer.length === 0)
			return;

		var col = $('<div class="qol-hud-toggle-col"/>');
		var selfTsb = this;
		this.mQoL_TurnOrderHovered = false;
		this.mQoL_MinimalBtnMode = null;

		var makeBtn = function( _initialText, _btnClass, _wrapClass )
		{
			var c = $('<div class="l-button-container ' + _wrapClass + '"/>');
			var l = $('<div class="l-button"/>');
			c.append(l);
			var b = null;
			if (typeof l.createTextButton === 'function')
			{
				b = l.createTextButton(_initialText, null, _btnClass, 6);
			}
			else
			{
				b = $('<div class="ui-control button-6 text-font-normal ' + _btnClass + '"><span class="label">' + _initialText + '</span></div>');
				l.append(b);
			}
			return { container: c, btn: b };
		};

		// 1. Turn Order Number toggle button ("0" = off, "1" = on; hover previews turn numbers)
		var toPair = makeBtn('0', 'qol-turn-order-btn', 'qol-turn-order-btn-container');
		toPair.btn.on('mouseenter.qolto', function()
		{
			selfTsb.mQoL_TurnOrderHovered = true;
			var ts = QoLCollection.ActiveTacticalScreen;
			if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				SQ.call(ts.mSQHandle, 'QoL_onTurnOrderButtonHover', true);
		});
		toPair.btn.on('mouseleave.qolto', function()
		{
			selfTsb.mQoL_TurnOrderHovered = false;
			var ts = QoLCollection.ActiveTacticalScreen;
			if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				SQ.call(ts.mSQHandle, 'QoL_onTurnOrderButtonHover', false);
		});
		toPair.btn.on('mousedown.qolto', function( _event )
		{
			if (_event.which === 1)
			{
				_event.preventDefault();
				_event.stopPropagation();
			}
		});
		toPair.btn.on('click.qolto', function( _event )
		{
			if (_event.which !== 1)
				return;
			_event.preventDefault();
			_event.stopPropagation();
			var ts = QoLCollection.ActiveTacticalScreen;
			if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				SQ.call(ts.mSQHandle, 'QoL_onTurnOrderButtonClick');
		});

		// 2. Minimal / Full UI toggle button ("!" = minimal threat-only mode, bar symbol = full bars mode)
		var minPair = makeBtn('', 'qol-minimal-btn', 'qol-minimal-btn-container');
		minPair.btn.on('mousedown.qolmin', function( _event )
		{
			if (_event.which === 1)
			{
				_event.preventDefault();
				_event.stopPropagation();
			}
		});
		minPair.btn.on('click.qolmin', function( _event )
		{
			if (_event.which !== 1)
				return;
			_event.preventDefault();
			_event.stopPropagation();
			var ts = QoLCollection.ActiveTacticalScreen;
			if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				SQ.call(ts.mSQHandle, 'QoL_onMinimalModeButtonClick');
		});

		col.append(toPair.container);
		col.append(minPair.container);

		// Mirror current visibility of the other wait/end buttons on creation
		if (this.mEndTurnButtonContainer !== null && this.mEndTurnButtonContainer !== undefined && this.mEndTurnButtonContainer.length > 0)
		{
			if (this.mEndTurnButtonContainer.hasClass('display-none'))
				col.addClass('display-none').css('opacity', 0);
			else
				col.addClass('display-block').css('opacity', 1);
		}

		topContainer.append(col);
		this.mQoL_ToggleCol = col;
		this.mQoL_TurnOrderBtnContainer = toPair.container;
		this.mQoL_TurnOrderBtn = toPair.btn;
		this.mQoL_MinimalBtnContainer = minPair.container;
		this.mQoL_MinimalBtn = minPair.btn;
		this.QoL_updateMinimalButtonSymbol(false);
	};

	// Suppress any third-party in-battle bag-swap UI (e.g. Extra Keybinds / Streamlined UI)
	// so QoL Collection's clickable bag quick-swap bar cleanly overrides it without overlap.
	TacticalScreenTurnSequenceBarModule.prototype.QoL_suppressThirdPartyBagBars = function()
	{
		if (this.mContainer === null || this.mContainer === undefined)
			return;

		var leftCol = this.mContainer.find('.left-container').first();
		if (leftCol.length > 0)
		{
			leftCol.children().each(function()
			{
				var ch = $(this);
				if (!ch.hasClass('status-effects-container') && !ch.hasClass('stats-panel') && !ch.hasClass('qol-bag-swap-col'))
					ch.addClass('qol-suppressed-third-party-bag');
			});
		}

		var statsPanel = this.mContainer.find('.stats-panel').first();
		if (statsPanel.length > 0)
		{
			statsPanel.children().each(function()
			{
				var ch = $(this);
				if (!ch.hasClass('header') && !ch.hasClass('content') && !ch.hasClass('qol-bag-swap-col'))
				{
					var cls = (ch.attr('class') || '').toLowerCase();
					if (cls.indexOf('bag') !== -1 || cls.indexOf('swap') !== -1 || cls.indexOf('slot') !== -1 || cls.indexOf('item') !== -1 || cls.indexOf('inv') !== -1)
						ch.addClass('qol-suppressed-third-party-bag');
				}
			});
		}

		var centerCol = this.mContainer.find('.center-container').first();
		if (centerCol.length > 0)
		{
			centerCol.children().each(function()
			{
				var ch = $(this);
				if (!ch.hasClass('left-container') && !ch.hasClass('right-container') && !ch.hasClass('qol-bag-swap-col'))
				{
					var cls = (ch.attr('class') || '').toLowerCase();
					if (cls.indexOf('bag') !== -1 || cls.indexOf('swap') !== -1 || cls.indexOf('slot') !== -1 || cls.indexOf('item') !== -1 || cls.indexOf('inv') !== -1)
						ch.addClass('qol-suppressed-third-party-bag');
				}
			});
		}

		this.mContainer.find('[class*="bag-slot"], [class*="bag_slot"], [class*="bag-container"], [class*="bagContainer"], [class*="swap-bag"], [class*="quick-swap"], [class*="ek-bag"], [class*="su-bag"], [class*="bag-items"]').each(function()
		{
			var el = $(this);
			if (!el.hasClass('qol-bag-swap-col') && !el.hasClass('qol-bag-slot') && el.closest('.qol-bag-swap-col').length === 0)
				el.addClass('qol-suppressed-third-party-bag');
		});
	};

	TacticalScreenTurnSequenceBarModule.prototype.QoL_ensureBagSwapBar = function()
	{
		if (this.mContainer === null || this.mContainer === undefined)
			return null;

		if (this.mQoL_BagSwapCol !== null && this.mQoL_BagSwapCol !== undefined && this.mQoL_BagSwapCol.length > 0)
			return this.mQoL_BagSwapCol;

		var leftCol = this.mContainer.find('.left-container').first();
		if (leftCol.length === 0)
			return null;

		var col = $('<div class="qol-bag-swap-col display-none"/>');
		leftCol.append(col);
		this.mQoL_BagSwapCol = col;
		return col;
	};

	TacticalScreenTurnSequenceBarModule.prototype.QoL_clearBagSwapSlots = function()
	{
		if (this.mQoL_BagSwapCol === null || this.mQoL_BagSwapCol === undefined)
			return;
		this.mQoL_BagSwapCol.find('.qol-bag-slot').each(function()
		{
			var el = $(this);
			if (typeof el.unbindTooltip === 'function')
				el.unbindTooltip();
			el.off('.qolbag');
		});
		this.mQoL_BagSwapCol.empty();
	};

	TacticalScreenTurnSequenceBarModule.prototype.QoL_renderBagSwapBar = function( _data )
	{
		var col = this.QoL_ensureBagSwapBar();
		if (col === null)
			return;

		this.QoL_clearBagSwapSlots();

		if (_data === null || _data === undefined || _data.visible !== true || !jQuery.isArray(_data.slots) || _data.slots.length === 0)
		{
			col.addClass('display-none');
			return;
		}

		// Override any third-party bag bar whenever our bar is active
		this.QoL_suppressThirdPartyBagBars();

		var entityId = _data.entityId;
		var slots = _data.slots;

		for (var i = 0; i < slots.length; ++i)
		{
			var s = slots[i];
			var slotEl = $('<div class="qol-bag-slot"/>');

			if (s.empty === true)
			{
				slotEl.addClass('qol-bag-empty');
				slotEl.append($('<span class="qol-bag-slot-num"/>').text('' + (s.slot + 1)));
				col.append(slotEl);
				continue;
			}

			slotEl.append($('<div class="qol-bag-hover"/>'));
			slotEl.append($('<span class="qol-bag-slot-num"/>').text('' + (s.slot + 1)));

			if (typeof s.icon === 'string' && s.icon.length > 0)
			{
				slotEl.append($('<img class="qol-bag-icon"/>').attr('src', Path.ITEMS + s.icon));
			}
			if (typeof s.overlay === 'string' && s.overlay.length > 0)
			{
				slotEl.append($('<img class="qol-bag-overlay"/>').attr('src', Path.ITEMS + s.overlay));
			}

			if (typeof s.ammoText === 'string' && s.ammoText.length > 0)
			{
				slotEl.append($('<span class="qol-bag-ammo"/>').text(s.ammoText));
			}

			if (s.isChangeable === true)
			{
				var apBadge = $('<span class="qol-bag-ap"/>').text('' + s.apCost);
				if (s.apCost <= 0)
					apBadge.addClass('qol-bag-ap-free');
				else if (s.affordable !== true)
					apBadge.addClass('qol-bag-ap-unaffordable');
				slotEl.append(apBadge);
			}

			if (s.isChangeable !== true || s.affordable !== true)
			{
				slotEl.addClass('qol-bag-disabled');
			}
			else
			{
				slotEl.addClass('qol-bag-clickable');
			}

			if (typeof slotEl.bindTooltip === 'function' && s.instanceId !== undefined && s.instanceId !== null)
			{
				slotEl.bindTooltip({
					contentType: 'ui-item',
					entityId: entityId,
					itemId: s.instanceId,
					itemOwner: 'entity'
				});
			}

			(function( _slotIdx, _el )
			{
				_el.on('mousedown.qolbag', function( _e )
				{
					_e.stopPropagation();
				});
				_el.on('click.qolbag', function( _e )
				{
					if (_e.which !== 1)
						return;
					_e.preventDefault();
					_e.stopPropagation();
					if (typeof Screens !== 'undefined' && Screens.Tooltip && Screens.Tooltip.isConnected && Screens.Tooltip.isConnected())
					{
						var mod = Screens.Tooltip.getModule('TooltipModule');
						if (mod !== null && typeof mod.hideTooltip === 'function')
							mod.hideTooltip();
					}
					var ts = QoLCollection.ActiveTacticalScreen;
					if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
						SQ.call(ts.mSQHandle, 'QoL_onBagSwapSlotClicked', _slotIdx);
				});
			})(s.slot, slotEl);

			col.append(slotEl);
		}

		col.removeClass('display-none');
	};

	QoLCollection.Hooks.TSB_destroyDIV = TacticalScreenTurnSequenceBarModule.prototype.destroyDIV;
	TacticalScreenTurnSequenceBarModule.prototype.destroyDIV = function()
	{
		this.QoL_clearBagSwapSlots();
		if (this.mQoL_BagSwapCol !== null && this.mQoL_BagSwapCol !== undefined)
		{
			this.mQoL_BagSwapCol.remove();
			this.mQoL_BagSwapCol = null;
		}
		if (this.mQoL_TurnOrderBtn !== null && this.mQoL_TurnOrderBtn !== undefined)
		{
			this.mQoL_TurnOrderBtn.off('.qolto');
			this.mQoL_TurnOrderBtn = null;
		}
		if (this.mQoL_MinimalBtn !== null && this.mQoL_MinimalBtn !== undefined)
		{
			this.mQoL_MinimalBtn.off('.qolmin');
			this.mQoL_MinimalBtn = null;
		}
		if (this.mQoL_ToggleCol !== null && this.mQoL_ToggleCol !== undefined)
		{
			this.mQoL_ToggleCol.remove();
			this.mQoL_ToggleCol = null;
		}
		this.mQoL_TurnOrderBtnContainer = null;
		this.mQoL_MinimalBtnContainer = null;
		this.mQoL_MinimalBtnMode = null;
		QoLCollection.Hooks.TSB_destroyDIV.call(this);
	};

	TacticalScreenTurnSequenceBarModule.prototype.QoL_relayoutSkills = function()
	{
		if (this.mSkillsContainer === null || this.mSkillsContainer === undefined)
			return;

		var vertical = (QoLCollection.HideTurnOrderBar === true);
		var skillNodes = this.mSkillsContainer.find('.l-skill');
		var count = skillNodes.length;
		if (count === 0)
			return;

		if (vertical)
		{
			var stepRem = (count <= 8) ? 4.4 : ((count <= 10) ? 4.0 : 3.7);
			skillNodes.each(function( idx )
			{
				var bottomRem = (count - 1 - idx) * stepRem;
				$(this).css({
					left: '0rem',
					bottom: bottomRem.toFixed(2) + 'rem'
				});
			});
			this.mSkillsContainer.css('height', (count * stepRem + 0.4).toFixed(2) + 'rem');
		}
		else
		{
			skillNodes.each(function( idx )
			{
				var el = $(this);
				var label = el.data('qol-skill-label');
				if (typeof label !== 'number')
					label = idx + 1;
				var bottom = 0.0 + Math.floor(label / 8) * 4.7;
				var left = 11.0 + (label - Math.floor(label / 8) * 7) * 4.2;
				el.css({
					left: left + 'rem',
					bottom: bottom + 'rem'
				});
			});
			this.mSkillsContainer.css('height', '');
		}
	};

	QoLCollection.Hooks.TSB_addSkillToList = TacticalScreenTurnSequenceBarModule.prototype.addSkillToList;
	TacticalScreenTurnSequenceBarModule.prototype.addSkillToList = function( _entity, _skill, _label )
	{
		QoLCollection.Hooks.TSB_addSkillToList.call(this, _entity, _skill, _label);

		if (this.mSkillsContainer === null || _skill === null || _skill === undefined)
			return;

		var lastSkillLayout = this.mSkillsContainer.find('.l-skill:last');
		if (lastSkillLayout.length > 0)
		{
			lastSkillLayout.data('qol-skill-label', _label);
			lastSkillLayout.data('qol-skill-id', _skill.id);
		}

		var lastSkill = lastSkillLayout.find('.skill:first');
		if (lastSkill.length > 0)
		{
			var entityId = _entity.id;
			var skillId = _skill.id;

			lastSkill.on('mouseenter.qolskill', function()
			{
				var ts = QoLCollection.ActiveTacticalScreen;
				if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				{
					SQ.call(ts.mSQHandle, 'QoL_onSkillBarHoverEnter', {
						entityId: entityId,
						skillId: skillId
					});
				}
			});

			lastSkill.on('mouseleave.qolskill', function()
			{
				var ts = QoLCollection.ActiveTacticalScreen;
				if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				{
					SQ.call(ts.mSQHandle, 'QoL_onSkillBarHoverLeave', {
						entityId: entityId,
						skillId: skillId
					});
				}
			});
		}

		if (QoLCollection.HideTurnOrderBar === true)
			this.QoL_relayoutSkills();

		if (QoLCollection.ActiveActionList !== null)
			QoLCollection.ActiveActionList.scheduleLayout();
	};

	QoLCollection.Hooks.TSB_showStatsPanel = TacticalScreenTurnSequenceBarModule.prototype.showStatsPanel;
	TacticalScreenTurnSequenceBarModule.prototype.showStatsPanel = function( _show, _instant )
	{
		if (this.mQoL_StatsWatchdog !== undefined && this.mQoL_StatsWatchdog !== null)
		{
			clearTimeout(this.mQoL_StatsWatchdog);
			this.mQoL_StatsWatchdog = null;
		}

		// Prevent a still-running fade-out animation's complete callback from firing during
		// velocity("finish", true) and re-adding display-none onto the bro's stats panel.
		if (_show === true && (_instant === undefined || typeof(_instant) !== 'boolean'))
		{
			var panels = [
				this.mStatsContainer,
				this.mEndTurnButtonContainer,
				this.mEndTurnAllButtonContainer,
				this.mWaitTurnButtonContainer,
				this.mWaitTurnAllButtonContainer,
				this.mQoL_ToggleCol,
				this.mSkillsContainer
			];
			for (var i = 0; i < panels.length; ++i)
			{
				var p = panels[i];
				if (p !== null && p !== undefined && p.length > 0)
				{
					p.velocity('stop', true);
					p.removeClass('display-none').addClass('display-block');
				}
			}
		}

		if (_show === false && this.mQoL_TurnOrderHovered === true)
		{
			this.mQoL_TurnOrderHovered = false;
			var ts = QoLCollection.ActiveTacticalScreen;
			if (ts !== null && ts !== undefined && ts.mSQHandle !== null)
				SQ.call(ts.mSQHandle, 'QoL_onTurnOrderButtonHover', false);
		}

		if (this.mQoL_ToggleCol !== null && this.mQoL_ToggleCol !== undefined && this.mQoL_ToggleCol.length > 0)
		{
			if (_instant !== undefined && typeof(_instant) === 'boolean')
			{
				this.mQoL_ToggleCol.css({ opacity: _show ? 1 : 0 });
				if (_show)
					this.mQoL_ToggleCol.removeClass('display-none').addClass('display-block');
				else
					this.mQoL_ToggleCol.addClass('display-none').removeClass('display-block');
			}
			else
			{
				this.mQoL_ToggleCol.velocity('stop', true).velocity(
					{ opacity: _show ? 1 : 0 },
					{
						duration: _show ? this.mStatsPanelFadeInTime : this.mStatsPanelFadeOutTime,
						easing: 'swing',
						begin: function()
						{
							if (_show)
								$(this).removeClass('display-none').addClass('display-block');
						},
						complete: function()
						{
							if (!_show)
								$(this).removeClass('display-block').addClass('display-none');
						}
					}
				);
			}
		}

		QoLCollection.Hooks.TSB_showStatsPanel.call(this, _show, _instant);
	};

	QoLCollection.Hooks.TSB_showEntitySkillbar = TacticalScreenTurnSequenceBarModule.prototype.showEntitySkillbar;
	TacticalScreenTurnSequenceBarModule.prototype.showEntitySkillbar = function( _show )
	{
		if (this.mQoL_StatsWatchdog !== undefined && this.mQoL_StatsWatchdog !== null)
		{
			clearTimeout(this.mQoL_StatsWatchdog);
			this.mQoL_StatsWatchdog = null;
		}

		if (_show === true && this.mSkillsContainer !== null && this.mSkillsContainer !== undefined)
		{
			this.mSkillsContainer.removeClass('display-none').addClass('display-block');
			if (QoLCollection.HideTurnOrderBar === true && typeof this.QoL_relayoutSkills === 'function')
				this.QoL_relayoutSkills();
		}

		QoLCollection.Hooks.TSB_showEntitySkillbar.call(this, _show);

		// When a player bro's abilities are shown at battle start, ensure the name & stats panel
		// to the left of the abilities was not left hidden by a rapid enemy-turn fade-out race.
		if (_show === true && this.mStatsContainer !== null && this.mStatsContainer !== undefined)
		{
			if (this.mStatsContainer.hasClass('display-none'))
			{
				this.showStatsPanel(true);
			}

			var self = this;
			this.mQoL_StatsWatchdog = setTimeout(function()
			{
				self.mQoL_StatsWatchdog = null;
				if (self.mStatsContainer === null || self.mSkillsContainer === null)
					return;
				var hasSkills = self.mSkillsContainer.find('.l-skill').length > 0;
				var skillsVisible = hasSkills && !self.mSkillsContainer.hasClass('display-none') && parseFloat(self.mSkillsContainer.css('opacity')) > 0.5;
				if (!skillsVisible)
					return;
				var statsHidden = self.mStatsContainer.hasClass('display-none') || parseFloat(self.mStatsContainer.css('opacity')) < 0.5;
				var turnBtnHidden = (self.mQoL_ToggleCol !== null && self.mQoL_ToggleCol !== undefined && self.mQoL_ToggleCol.length > 0) &&
					(self.mQoL_ToggleCol.hasClass('display-none') || parseFloat(self.mQoL_ToggleCol.css('opacity')) < 0.5);
				if (statsHidden || turnBtnHidden)
				{
					self.showStatsPanel(true, true);
				}
			}, 280);
		}

		if (QoLCollection.ActiveActionList !== null)
		{
			if (_show)
				QoLCollection.ActiveActionList.scheduleLayout();
			else
				QoLCollection.ActiveActionList.hide();
		}
	};
}

// Append stacked remaining armor (top) and remaining HP (bottom) % destroyed next to
// Reforged's native hit-chance values on both toHit (player attack) and toBeHit (enemy attack,
// with a lethal skull icon when an enemy hit can one-shot the subject).
// Called idempotently at parse time AND in TacticalScreen.createDIV/show so JS load order can never miss it.
QoLCollection.ensureRFHitchanceHook = function()
{
	if (typeof RF_HitchanceOverlay === 'undefined' || !RF_HitchanceOverlay.prototype || typeof RF_HitchanceOverlay.prototype.fillLabel !== 'function')
		return;
	if (RF_HitchanceOverlay.prototype.fillLabel.__qolDmgWrapped === true)
		return;

	var appendPartDmg = function( _row, _partData, _allowOneShotSkull )
	{
		if (_row.length === 0 || _partData === null || _partData === undefined)
			return;

		var armPct = (typeof _partData.qolArmorPct === 'number' && _partData.qolArmorPct > 0) ? Math.round(_partData.qolArmorPct) : 0;
		var hpPct = (typeof _partData.qolHpPct === 'number' && _partData.qolHpPct > 0) ? Math.round(_partData.qolHpPct) : 0;
		var isOneShot = (_allowOneShotSkull === true && _partData.qolOneShot === true);
		if (armPct <= 0 && hpPct <= 0 && !isOneShot)
			return;

		var valSpan = _row.children('.rf-hitchance-value').first();
		if (valSpan.length === 0)
			return;

		// Wrap the hit-chance value in a vertical column so the armor & HP damage % sit side-by-side
		// directly beneath the hit-chance number (and NOT under the ability icon).
		var valCol = $('<div class="qol-rf-val-col"/>');
		var valTop = $('<div class="qol-rf-val-top"/>');
		valCol.insertBefore(valSpan);
		valTop.append(valSpan);
		if (isOneShot)
		{
			valTop.append($('<img class="qol-rf-oneshot-skull"/>').attr('src', Path.GFX + 'ui/icons/kills.png'));
		}
		valCol.append(valTop);

		if (armPct > 0 || hpPct > 0)
		{
			var dmgWrap = $('<div class="qol-rf-dmg-group"/>');
			if (armPct > 0)
			{
				dmgWrap.append($('<span class="qol-rf-dmg qol-rf-dmg-armor"/>').text('-' + armPct + '%'));
			}
			if (hpPct > 0)
			{
				var hpSpan = $('<span class="qol-rf-dmg qol-rf-dmg-hp"/>').text('-' + hpPct + '%');
				if (_partData.qolHpLethal === true || isOneShot)
					hpSpan.addClass('qol-rf-dmg-lethal');
				dmgWrap.append(hpSpan);
			}
			valCol.append(dmgWrap);
		}
	};

	QoLCollection.Hooks.RF_HitchanceOverlay_fillLabel = RF_HitchanceOverlay.prototype.fillLabel;
	var wrappedFillLabel = function( _label, _data, _context )
	{
		QoLCollection.Hooks.RF_HitchanceOverlay_fillLabel.call(this, _label, _data, _context);

		if (_label === null || _label === undefined || _data === null || _data === undefined)
			return;

		if (_data.toHit)
			appendPartDmg(_label.children('.rf-hitchance-to-hit').first(), _data.toHit, false);

		if (_data.toBeHit)
			appendPartDmg(_label.children('.rf-hitchance-to-be-hit').first(), _data.toBeHit, true);
	};
	wrappedFillLabel.__qolDmgWrapped = true;
	RF_HitchanceOverlay.prototype.fillLabel = wrappedFillLabel;
};

QoLCollection.ensureRFHitchanceHook();
