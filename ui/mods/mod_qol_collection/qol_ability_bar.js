"use strict";

// Multi-menu manager for floating one-click ability & weapon swap bars.
// Mounted directly on .root-screen (above .tooltip-screen) so ability menus ALWAYS
// draw above character/ability tooltips. Automatically separates conflicting menus
// so they never overlap each other, and notifies TooltipModule to move conflicting
// hover tooltips out of the way.
var QoL_AbilityBar = function( _callbacks )
{
	this.mContainer = null;
	this.mCallbacks = _callbacks;
	this.mMenus = {};				// id -> { id, el, buttons, data, anchor, rect }
	this.mMenuOrder = [];			// array of menu ids
	this.mHoveredMenuId = null;
};

QoL_AbilityBar.prototype.create = function( _parentDiv )
{
	this.mContainer = $('<div class="qol-ability-overlay"/>');
	var rootScreen = $('.root-screen');
	if (rootScreen.length > 0)
		rootScreen.append(this.mContainer);
	else
		_parentDiv.append(this.mContainer);

	QoLCollection.ActiveAbilityBar = this;
};

QoL_AbilityBar.prototype.destroy = function()
{
	this.hideAll();
	if (QoLCollection.ActiveAbilityBar === this)
		QoLCollection.ActiveAbilityBar = null;

	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

QoL_AbilityBar.prototype.getVisibleMenuRects = function()
{
	var rects = [];
	for (var i = 0; i < this.mMenuOrder.length; ++i)
	{
		var menu = this.mMenus[this.mMenuOrder[i]];
		if (menu !== undefined && menu.rect !== null)
		{
			rects.push({
				id: menu.id,
				left: menu.rect.left,
				top: menu.rect.top,
				width: menu.rect.width,
				height: menu.rect.height
			});
		}
	}
	return rects;
};

QoL_AbilityBar.prototype.destroyMenuEntry = function( _menu )
{
	if (_menu === undefined || _menu === null)
		return;

	for (var i = 0; i < _menu.buttons.length; ++i)
	{
		_menu.buttons[i].unbindTooltip();
		_menu.buttons[i].off('.qol');
	}
	_menu.buttons = [];
	if (_menu.el !== null)
	{
		_menu.el.off('.qol');
		_menu.el.remove();
		_menu.el = null;
	}
};

QoL_AbilityBar.prototype.formatDmgRange = function( _cur, _avg, _err )
{
	if (_err !== undefined && _err !== null && _err > 0)
		return _cur + '-' + _avg + '\u00b1' + _err + '%';
	return _cur + '-' + _avg + '%';
};

QoL_AbilityBar.prototype.createSkillButton = function( _entityId, _tileX, _tileY, _skill )
{
	var self = this;
	var btn = $('<div class="qol-bar-btn qol-skill-btn"/>');

	var iconWrap = $('<div class="qol-btn-icon-wrap"/>');
	var img = $('<img class="qol-btn-icon"/>');
	img.attr('src', Path.GFX + _skill.icon);
	iconWrap.append(img);

	if (_skill.showApCost === true && _skill.apCost !== null && _skill.apCost !== undefined)
	{
		var apBadge = $('<div class="qol-btn-ap"/>').text(_skill.apCost);
		if (_skill.apCost === 0)
			apBadge.addClass('qol-ap-free');
		iconWrap.append(apBadge);
	}

	var hasHC = (_skill.hitchance !== null && _skill.hitchance !== undefined);
	var hasStatus = (_skill.statusChance !== null && _skill.statusChance !== undefined);
	var isCompact = (_skill.compact === true);
	if (hasHC)
	{
		var hcBadge = $('<div class="qol-btn-hc"/>')
			.text(_skill.hitchance + '%')
			.css('color', QoLCollection.getHitchanceColor(_skill.hitchance, false));
		iconWrap.append(hcBadge);
	}
	else if (isCompact && hasStatus)
	{
		var stIconBadge = $('<div class="qol-btn-hc qol-btn-hc-status"/>')
			.text(_skill.statusChance + '%');
		iconWrap.append(stIconBadge);
	}
	btn.append(iconWrap);

	var showStatusRow = (hasStatus && !isCompact);
	var hasDmg = (!hasStatus && _skill.dmgPreview !== null && _skill.dmgPreview !== undefined);
	var hasKill = (_skill.killChance !== null && _skill.killChance !== undefined && _skill.killChance > 0);
	if (showStatusRow || hasDmg || hasKill)
	{
		btn.addClass('qol-has-stats');
		var stats = $('<div class="qol-btn-stats"/>');
		if (showStatusRow)
		{
			var statusBadge = $('<div class="qol-btn-status"/>')
				.text(_skill.statusChance + '%');
			stats.append(statusBadge);
		}
		else if (hasDmg)
		{
			var dp = _skill.dmgPreview;
			var showBody = (dp.headChance < 100);
			var showHead = (dp.headChance > 0);

			if (showBody)
			{
				if (dp.bodyHasArmor === true)
				{
					var bodyArmRow = $('<div class="qol-dmg-row qol-dmg-armor-row"/>');
					bodyArmRow.append($('<span class="qol-dmg-armor"/>').text(this.formatDmgRange(dp.bodyCurArmorPct, dp.bodyArmorPct, dp.bodyArmorErr)));
					stats.append(bodyArmRow);
				}

				var bodyHpRow = $('<div class="qol-dmg-row qol-dmg-hp-row"/>');
				bodyHpRow.append($('<span class="qol-dmg-hp"/>').text(this.formatDmgRange(dp.curHpPct, dp.bodyHpPct, dp.bodyHpErr)));
				if (dp.bodyAvgKills === true)
					bodyHpRow.append($('<img class="qol-dmg-skull"/>').attr('src', Path.GFX + 'ui/icons/kills.png'));
				stats.append(bodyHpRow);
			}

			if (showHead)
			{
				if (dp.headHasArmor === true)
				{
					var headArmRow = $('<div class="qol-dmg-row qol-dmg-armor-row qol-dmg-head-start"/>');
					if (showBody)
						headArmRow.addClass('qol-dmg-section-sep');
					headArmRow.append($('<span class="qol-dmg-armor"/>').text(this.formatDmgRange(dp.headCurArmorPct, dp.headArmorPct, dp.headArmorErr)));
					stats.append(headArmRow);
				}

				var headHpRow = $('<div class="qol-dmg-row qol-dmg-hp-row qol-dmg-head"/>');
				if (showBody && dp.headHasArmor !== true)
					headHpRow.addClass('qol-dmg-section-sep');
				headHpRow.append($('<span class="qol-dmg-hp"/>').text(this.formatDmgRange(dp.curHpPct, dp.headHpPct, dp.headHpErr)));
				if (dp.headAvgKills === true)
					headHpRow.append($('<img class="qol-dmg-skull"/>').attr('src', Path.GFX + 'ui/icons/kills.png'));
				headHpRow.append($('<span class="qol-dmg-headpct"/>').text(dp.headChance + '%'));
				stats.append(headHpRow);
			}
		}
		if (hasKill)
		{
			var killBadge = $('<div class="qol-btn-kill"/>');
			if (_skill.killChance >= 100)
				killBadge.addClass('qol-kill-guaranteed');
			killBadge.append($('<img class="qol-kill-icon"/>').attr('src', Path.GFX + 'ui/icons/kills.png'));
			killBadge.append($('<span class="qol-kill-value"/>')
				.text(_skill.killChance + '%')
				.css('color', QoLCollection.getKillChanceColor(_skill.killChance)));
			stats.append(killBadge);
		}
		btn.append(stats);
	}

	btn.bindTooltip({
		contentType: 'ui-element',
		entityId: _entityId,
		elementId: 'qol_skill:' + _skill.id,
		elementOwner: _tileX + ',' + _tileY,
		yOffset: 8
	});

	btn.on('mouseenter.qol', function()
	{
		btn.addClass('qol-is-hovered');
		self.mCallbacks.onSkillHoverEnter({
			skillId: _skill.id,
			tileX: _tileX,
			tileY: _tileY
		});
	});

	var pressedOnBtn = false;
	var firedClick = false;
	var triggerSkillClick = function()
	{
		if (firedClick)
			return;
		firedClick = true;
		pressedOnBtn = false;
		QoLCollection.hideTooltip();
		self.mCallbacks.onSkillClicked({
			skillId: _skill.id,
			tileX: _tileX,
			tileY: _tileY
		});
	};

	btn.on('mouseleave.qol', function()
	{
		pressedOnBtn = false;
		btn.removeClass('qol-is-hovered');
		self.mCallbacks.onSkillHoverLeave({
			skillId: _skill.id,
			tileX: _tileX,
			tileY: _tileY
		});
	});

	btn.on('mousedown.qol', function( _event )
	{
		if (_event.which === 1)
		{
			pressedOnBtn = true;
			firedClick = false;
			_event.preventDefault();
			_event.stopPropagation();
		}
	});

	btn.on('mouseup.qol', function( _event )
	{
		if (_event.which !== 1)
			return;

		_event.preventDefault();
		_event.stopPropagation();
		if (pressedOnBtn)
			triggerSkillClick();
	});

	btn.on('click.qol', function( _event )
	{
		if (_event.which !== 1)
			return;

		_event.preventDefault();
		_event.stopPropagation();
		triggerSkillClick();
	});

	return btn;
};

QoL_AbilityBar.prototype.createSwapButton = function( _entityId, _swap )
{
	var self = this;
	var btn = $('<div class="qol-bar-btn qol-swap-btn"/>');
	if (!_swap.isAffordable)
		btn.addClass('qol-unaffordable');

	var iconWrap = $('<div class="qol-btn-icon-wrap"/>');
	var img = $('<img class="qol-btn-icon qol-swap-icon"/>');
	img.attr('src', Path.ITEMS + _swap.icon);
	iconWrap.append(img);

	if (_swap.apCost !== null && _swap.apCost !== undefined)
	{
		var apBadge = $('<div class="qol-btn-ap qol-swap-ap"/>').text(_swap.apCost);
		if (_swap.apCost === 0)
			apBadge.addClass('qol-ap-free');
		else if (!_swap.isAffordable)
			apBadge.addClass('qol-ap-denied');
		iconWrap.append(apBadge);
	}
	btn.append(iconWrap);

	btn.bindTooltip({
		contentType: 'ui-item',
		entityId: _entityId,
		itemId: _swap.instanceId,
		itemOwner: 'entity',
		yOffset: 8
	});

	btn.on('mouseenter.qol', function()
	{
		btn.addClass('qol-is-hovered');
		self.mCallbacks.onSwapHoverEnter({
			instanceId: _swap.instanceId,
			bagSlot: _swap.bagSlot,
			apCost: _swap.apCost
		});
	});

	var pressedOnSwap = false;
	var firedSwap = false;
	var triggerSwapClick = function()
	{
		if (firedSwap)
			return;
		firedSwap = true;
		pressedOnSwap = false;
		QoLCollection.hideTooltip();
		self.mCallbacks.onSwapClicked({
			instanceId: _swap.instanceId,
			bagSlot: _swap.bagSlot
		});
	};

	btn.on('mouseleave.qol', function()
	{
		pressedOnSwap = false;
		btn.removeClass('qol-is-hovered');
		self.mCallbacks.onSwapHoverLeave();
	});

	btn.on('mousedown.qol', function( _event )
	{
		if (_event.which === 1)
		{
			pressedOnSwap = true;
			firedSwap = false;
			_event.preventDefault();
			_event.stopPropagation();
		}
	});

	btn.on('mouseup.qol', function( _event )
	{
		if (_event.which !== 1)
			return;

		_event.preventDefault();
		_event.stopPropagation();
		if (pressedOnSwap)
			triggerSwapClick();
	});

	btn.on('click.qol', function( _event )
	{
		if (_event.which !== 1)
			return;

		_event.preventDefault();
		_event.stopPropagation();
		triggerSwapClick();
	});

	return btn;
};

QoL_AbilityBar.prototype.getEffectiveScale = function( _baseScale, _anchor )
{
	var base = (_baseScale !== undefined && _baseScale !== null && _baseScale > 0) ? _baseScale : 1.0;
	var zoom = (_anchor !== undefined && _anchor !== null && _anchor.zoom !== undefined && _anchor.zoom > 0) ? _anchor.zoom : 1.0;
	var eff = base / zoom;
	if (eff < 0.35) eff = 0.35;
	if (eff > 2.0) eff = 2.0;
	return eff;
};

QoL_AbilityBar.prototype.applyMenuScaleCSS = function( _el, _effScale )
{
	if (Math.abs(_effScale - 1.0) > 0.001)
	{
		_el.css({
			'-webkit-transform-origin': '0 0',
			'transform-origin': '0 0',
			'-webkit-transform': 'scale(' + _effScale + ')',
			'transform': 'scale(' + _effScale + ')'
		});
	}
	else
	{
		_el.css({
			'-webkit-transform': '',
			'transform': ''
		});
	}
};

QoL_AbilityBar.prototype.createMenuElement = function( _data )
{
	var self = this;
	var bar = $('<div class="qol-ability-bar"/>');
	if (_data.isSelfTile)
		bar.addClass('qol-self-menu');
	if (_data.opacity !== undefined && _data.opacity !== null)
		bar.css('opacity', _data.opacity);

	var scale = (_data.scale !== undefined && _data.scale !== null && _data.scale > 0) ? _data.scale : 1.0;
	var effScale = this.getEffectiveScale(scale, _data.anchor);
	this.applyMenuScaleCSS(bar, effScale);

	var buttons = [];
	var skills = jQuery.isArray(_data.skills) ? _data.skills : [];
	var swaps = jQuery.isArray(_data.swaps) ? _data.swaps : [];

	var i, btn;
	for (i = 0; i < skills.length; ++i)
	{
		btn = this.createSkillButton(_data.entityId, _data.tileX, _data.tileY, skills[i]);
		if (i > 0)
			btn.addClass('qol-btn-spaced');
		bar.append(btn);
		buttons.push(btn);
	}

	if (skills.length > 0 && swaps.length > 0)
	{
		bar.append($('<div class="qol-bar-divider"/>'));
	}

	for (i = 0; i < swaps.length; ++i)
	{
		btn = this.createSwapButton(_data.entityId, swaps[i]);
		if (i > 0)
			btn.addClass('qol-btn-spaced');
		bar.append(btn);
		buttons.push(btn);
	}

	var menuId = _data.id;
	var tileX = _data.tileX;
	var tileY = _data.tileY;

	bar.on('mouseenter.qol', function()
	{
		self.mHoveredMenuId = menuId;
		bar.addClass('qol-menu-hovered');
		self.mCallbacks.onBarMouseEnter({ tileX: tileX, tileY: tileY });
	});

	bar.on('mouseleave.qol', function()
	{
		bar.removeClass('qol-menu-hovered');
		if (self.mHoveredMenuId === menuId)
		{
			self.mHoveredMenuId = null;
			self.mCallbacks.onBarMouseLeave();
		}
	});

	bar.on('mousedown.qol', function( _event )
	{
		_event.stopPropagation();
	});

	bar.on('mouseup.qol', function( _event )
	{
		_event.stopPropagation();
	});

	bar.on('click.qol', function( _event )
	{
		_event.stopPropagation();
	});

	bar.on('contextmenu.qol', function( _event )
	{
		_event.preventDefault();
		_event.stopPropagation();
		QoLCollection.hideTooltip();
		bar.removeClass('qol-menu-hovered');
		self.mHoveredMenuId = null;
		if (_data.isClickPopup === true && self.mCallbacks.onPopupDismiss)
			self.mCallbacks.onPopupDismiss();
		else
			self.mCallbacks.onBarMouseLeave();
		return false;
	});

	this.mContainer.append(bar);
	return {
		id: menuId,
		el: bar,
		buttons: buttons,
		data: _data,
		scale: scale,
		anchor: _data.anchor,
		rect: null
	};
};

QoL_AbilityBar.prototype.setMenus = function( _menus )
{
	if (this.mContainer === null || !jQuery.isArray(_menus))
		return;

	if (_menus.length === 0)
	{
		this.hideAll();
		return;
	}

	// Preserve hovered menu id if it still exists in the new set
	var prevHoveredId = this.mHoveredMenuId;
	var prevRects = {};
	var i;
	for (i = 0; i < this.mMenuOrder.length; ++i)
	{
		var oldMenu = this.mMenus[this.mMenuOrder[i]];
		if (oldMenu !== undefined && oldMenu.rect !== null)
			prevRects[oldMenu.id] = oldMenu.rect;
		this.destroyMenuEntry(oldMenu);
	}

	this.mMenus = {};
	this.mMenuOrder = [];
	this.mHoveredMenuId = null;

	for (i = 0; i < _menus.length; ++i)
	{
		var data = _menus[i];
		var skills = jQuery.isArray(data.skills) ? data.skills : [];
		var swaps = jQuery.isArray(data.swaps) ? data.swaps : [];
		if (skills.length === 0 && swaps.length === 0)
			continue;

		var entry = this.createMenuElement(data);
		if (entry.id === prevHoveredId)
		{
			this.mHoveredMenuId = entry.id;
			entry.el.addClass('qol-menu-hovered');
			if (entry.id in prevRects)
				entry.prevRect = prevRects[entry.id];
		}
		this.mMenus[entry.id] = entry;
		this.mMenuOrder.push(entry.id);
	}

	this.layoutMenus();
};

QoL_AbilityBar.prototype.updatePositions = function( _positions )
{
	if (this.mContainer === null || !jQuery.isArray(_positions) || this.mMenuOrder.length === 0)
		return;

	for (var i = 0; i < _positions.length; ++i)
	{
		var item = _positions[i];
		var menu = this.mMenus[item.id];
		if (menu !== undefined)
		{
			menu.anchor = item.anchor;
			delete menu.prevRect;
		}
	}

	this.layoutMenus();
};

QoL_AbilityBar.prototype.layoutMenus = function()
{
	if (this.mContainer === null || this.mMenuOrder.length === 0)
		return;

	var containerW = this.mContainer.width();
	var containerH = this.mContainer.height();
	var centerX = containerW / 2;
	var centerY = containerH / 2;
	var minX = 10;
	var maxX = containerW - 10;
	var minY = 65;
	var maxY = containerH - 10;
	var bottomSafeY = containerH - 175;

	var boxes = [];
	var i, menu, anchor, barW, barH, tileX, tileY, userOffX, userOffY, idealLeft, idealTop, isHovered;
	var avoidChars = false;

	for (i = 0; i < this.mMenuOrder.length; ++i)
	{
		menu = this.mMenus[this.mMenuOrder[i]];
		if (menu === undefined || menu.el === null || menu.anchor === null)
			continue;

		anchor = menu.anchor;
		if (menu.data && menu.data.avoidChars === true)
			avoidChars = true;

		var isClickPopup = (menu.data && menu.data.isClickPopup === true);
		var effScale = isClickPopup ? menu.scale : this.getEffectiveScale(menu.scale, anchor);
		this.applyMenuScaleCSS(menu.el, effScale);

		barW = menu.el.outerWidth() * effScale;
		barH = menu.el.outerHeight() * effScale;

		if (isClickPopup && menu.data.clickX !== undefined && menu.data.clickY !== undefined)
		{
			tileX = menu.data.clickX * containerW;
			tileY = menu.data.clickY * containerH;
			userOffX = 0;
			userOffY = 0;
			idealLeft = tileX - (barW / 2);
			idealTop = tileY + 8;
			if (idealTop + barH > bottomSafeY)
			{
				idealTop = tileY - barH - 8;
			}
		}
		else
		{
			tileX = centerX + anchor.x;
			tileY = centerY + anchor.y;
			userOffX = (anchor.userOffsetX !== undefined && anchor.userOffsetX !== null) ? anchor.userOffsetX : 0;
			userOffY = (anchor.userOffsetY !== undefined && anchor.userOffsetY !== null) ? anchor.userOffsetY : 0;

			idealLeft = tileX - (barW / 2) + userOffX;
			idealTop = tileY + anchor.offsetDown + userOffY;

			// Flip above the tile center if default placement would collide with the bottom HUD
			if (userOffY >= 0 && idealTop + barH > bottomSafeY)
			{
				idealTop = tileY - anchor.offsetUp - barH - userOffY;
			}
		}

		var box = {
			menu: menu,
			left: idealLeft,
			top: idealTop,
			width: barW,
			height: barH,
			tileX: tileX + userOffX,
			tileY: tileY + userOffY,
			idealLeft: idealLeft,
			idealTop: idealTop,
			locked: isClickPopup
		};

		isHovered = (menu.id === this.mHoveredMenuId);
		if (isHovered)
		{
			box.locked = true;
			// Keep a hovered menu steady at its previous position during button refreshes (e.g. weapon swap)
			if (menu.prevRect !== undefined && menu.prevRect !== null)
			{
				box.left = menu.prevRect.left;
				box.top = menu.prevRect.top;
			}
		}

		QoLCollection.Layout.clampRect(box, minX, minY, maxX, maxY);
		boxes.push(box);
	}

	// Deterministic priority order: hovered menu first, then acting character, then top-to-bottom, left-to-right
	boxes.sort(function( _a, _b )
	{
		if (_a.locked !== _b.locked)
			return _a.locked ? -1 : 1;
		if (_a.menu.data.isSelfTile !== _b.menu.data.isSelfTile)
			return _a.menu.data.isSelfTile ? -1 : 1;
		if (Math.abs(_a.idealTop - _b.idealTop) > 1)
			return _a.idealTop - _b.idealTop;
		return _a.idealLeft - _b.idealLeft;
	});

	if (avoidChars && jQuery.isArray(QoLCollection.CharacterRects) && QoLCollection.CharacterRects.length > 0)
	{
		var absCharRects = [];
		for (i = 0; i < QoLCollection.CharacterRects.length; ++i)
		{
			var cr = QoLCollection.CharacterRects[i];
			var cl = centerX + cr.left;
			var ct = centerY + cr.top;
			if (cl + cr.width < 0 || cl > containerW || ct + cr.height < 0 || ct > containerH)
				continue;
			absCharRects.push({ left: cl, top: ct, width: cr.width, height: cr.height });
		}

		var placed = [];
		for (i = 0; i < boxes.length; ++i)
		{
			var bx = boxes[i];
			if (!bx.locked)
			{
				var pos = QoLCollection.Layout.findNonOverlappingMenuPos(bx, placed, absCharRects, minX, minY, maxX, maxY, bottomSafeY);
				bx.left = pos.left;
				bx.top = pos.top;
			}
			placed.push(bx);
		}
	}
	else
	{
		// Separate overlapping ability menus so they never cover one another
		QoLCollection.Layout.separateBoxes(boxes, 4, minX, minY, maxX, maxY);
	}

	for (i = 0; i < boxes.length; ++i)
	{
		var b = boxes[i];
		var left = Math.round(b.left);
		var top = Math.round(b.top);
		b.menu.rect = { left: left, top: top, width: b.width, height: b.height };
		b.menu.el.css({ left: left + 'px', top: top + 'px' });
	}

	// If a tooltip is currently visible, nudge it out of the way of any conflicting ability menu
	QoLCollection.repositionActiveTooltip();
};

QoL_AbilityBar.prototype.hideAll = function()
{
	if (this.mMenuOrder.length === 0)
		return;

	for (var i = 0; i < this.mMenuOrder.length; ++i)
	{
		this.destroyMenuEntry(this.mMenus[this.mMenuOrder[i]]);
	}
	this.mMenus = {};
	this.mMenuOrder = [];
	this.mHoveredMenuId = null;
};
