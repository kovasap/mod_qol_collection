"use strict";

// Skill-Bar Target List UI controller.
// Renders a vertical column of clickable target portraits directly above each usable
// targeted ability icon in the bottom Turn Sequence Bar skill bar.
// Hovering a target portrait previews the ability and blinks all hit targets yellow
// (including all AOE targets); clicking executes the ability in one click.
var QoL_ActionList = function( _callbacks )
{
	this.mContainer = null;
	this.mCallbacks = _callbacks;
	this.mColumns = [];				// { skillId, el, body, buttons }
	this.mRowEntries = [];			// { rowKey, targetId, skillId, el, data }
	this.mOpacity = 1.0;
	this.mFocus = null;
	this.mLayoutTimer = null;
	this.mHoveredColCount = 0;
	this.mHorizontal = false;
};

QoL_ActionList.prototype.setHorizontalMode = function( _horizontal )
{
	var next = (_horizontal === true);
	if (this.mHorizontal === next)
		return;
	this.mHorizontal = next;
	for (var i = 0; i < this.mColumns.length; ++i)
	{
		this.mColumns[i].el.toggleClass('qol-sb-horizontal', next);
	}
};

QoL_ActionList.prototype.create = function( _parentDiv )
{
	this.mContainer = $('<div class="qol-action-list-overlay"/>');
	var rootScreen = $('.root-screen');
	if (rootScreen.length > 0)
		rootScreen.append(this.mContainer);
	else
		_parentDiv.append(this.mContainer);

	QoLCollection.ActiveActionList = this;
};

QoL_ActionList.prototype.destroy = function()
{
	this.hide();
	if (QoLCollection.ActiveActionList === this)
		QoLCollection.ActiveActionList = null;

	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

QoL_ActionList.prototype.getVisibleMenuRects = function()
{
	var rects = [];
	for (var i = 0; i < this.mColumns.length; ++i)
	{
		var col = this.mColumns[i];
		if (col.rect !== null)
		{
			rects.push({
				id: 'qol_sb_' + col.skillId,
				left: col.rect.left,
				top: col.rect.top,
				width: col.rect.width,
				height: col.rect.height
			});
		}
	}
	return rects;
};

QoL_ActionList.prototype.frameMiniPortrait = function( _imgEl, _wrapEl, _offsetX, _offsetY )
{
	var imgDom = _imgEl[0];
	if (imgDom === undefined || imgDom === null || imgDom.naturalWidth <= 0 || imgDom.naturalHeight <= 0)
		return;

	var boxW = _wrapEl.innerWidth() || 34;
	var boxH = _wrapEl.innerHeight() || 28;
	var natW = imgDom.naturalWidth;
	var natH = imgDom.naturalHeight;

	var scale = Math.min(boxW / natW, boxH / natH) * 1.45;
	var newW = natW * scale;
	var newH = natH * scale;
	var offX = (typeof _offsetX === 'number') ? _offsetX : 0;
	var offY = (typeof _offsetY === 'number') ? _offsetY : 0;

	var marginLeft = (boxW - newW + offX * scale) / 2;
	var marginTop = (boxH - newH + offY * scale) / 2 + boxH * 0.14;

	_imgEl.css({
		width: newW.toFixed(1) + 'px',
		height: newH.toFixed(1) + 'px',
		'margin-left': marginLeft.toFixed(1) + 'px',
		'margin-top': marginTop.toFixed(1) + 'px',
		opacity: 1
	});
};

QoL_ActionList.prototype.createTargetButton = function( _t )
{
	var self = this;
	var btn = $('<div class="qol-sb-target"/>');
	if (_t.isSelf === true)
		btn.addClass('qol-al-target-self');
	else if (_t.isAlly === true)
		btn.addClass('qol-al-target-ally');
	else
		btn.addClass('qol-al-target-enemy');

	// Mini target portrait with hit chance (or yellow status chance) filling the portrait transparently
	var portraitWrap = $('<div class="qol-sb-portrait-wrap"/>');
	if (_t.targetImagePath !== null && _t.targetImagePath !== undefined && _t.targetImagePath !== '')
	{
		var pImg = $('<img class="qol-sb-portrait-img"/>');
		pImg.css('opacity', 0);
		pImg.on('load.qol', function()
		{
			self.frameMiniPortrait(pImg, portraitWrap, _t.targetImageOffsetX, _t.targetImageOffsetY);
		});
		pImg.attr('src', Path.PROCEDURAL + _t.targetImagePath);
		portraitWrap.append(pImg);
		if (pImg[0] && pImg[0].complete && pImg[0].naturalWidth > 0)
		{
			self.frameMiniPortrait(pImg, portraitWrap, _t.targetImageOffsetX, _t.targetImageOffsetY);
		}
	}

	var hasHC = (_t.hitchance !== null && _t.hitchance !== undefined);
	var hasStatus = (_t.statusChance !== null && _t.statusChance !== undefined);
	if (hasHC)
	{
		var hcBadge = $('<div class="qol-sb-hc"/>')
			.text(_t.hitchance + '%')
			.css('color', QoLCollection.getHitchanceColor(_t.hitchance, false));
		portraitWrap.append(hcBadge);
	}
	else if (hasStatus)
	{
		var stBadge = $('<div class="qol-sb-hc qol-sb-status"/>').text(_t.statusChance + '%');
		portraitWrap.append(stBadge);
	}

	if (typeof _t.lethalState === 'number' && _t.lethalState >= 1)
	{
		var skullPip = $('<img class="qol-sb-lethal-pip"/>')
			.attr('src', Path.GFX + 'ui/icons/kills.png');
		if (_t.lethalState >= 2)
			skullPip.addClass('qol-sb-lethal-guaranteed');
		portraitWrap.append(skullPip);
	}
	btn.append(portraitWrap);

	btn.bindTooltip({
		contentType: 'ui-element',
		entityId: _t.entityId,
		elementId: 'qol_skill:' + _t.skillId,
		elementOwner: _t.tileX + ',' + _t.tileY,
		yOffset: 8
	});

	btn.on('mouseenter.qol', function()
	{
		btn.addClass('qol-al-row-hovered');
		self.mCallbacks.onRowHoverEnter({
			rowKey: _t.rowKey,
			skillId: _t.skillId,
			targetId: _t.targetId,
			tileX: _t.tileX,
			tileY: _t.tileY
		});
	});

	btn.on('mouseleave.qol', function()
	{
		btn.removeClass('qol-al-row-hovered');
		self.mCallbacks.onRowHoverLeave({
			rowKey: _t.rowKey,
			skillId: _t.skillId,
			targetId: _t.targetId,
			tileX: _t.tileX,
			tileY: _t.tileY
		});
	});

	btn.on('mousedown.qol', function( _event )
	{
		if (_event.which === 1)
		{
			_event.preventDefault();
			_event.stopPropagation();
		}
	});

	btn.on('click.qol', function( _event )
	{
		if (_event.which !== 1)
			return;

		_event.preventDefault();
		_event.stopPropagation();
		QoLCollection.hideTooltip();
		self.mCallbacks.onRowClicked({
			rowKey: _t.rowKey,
			skillId: _t.skillId,
			targetId: _t.targetId,
			tileX: _t.tileX,
			tileY: _t.tileY
		});
	});

	return btn;
};

QoL_ActionList.prototype.destroyColumns = function( _notifyLeave )
{
	if (this.mLayoutTimer !== null)
	{
		clearTimeout(this.mLayoutTimer);
		this.mLayoutTimer = null;
	}

	for (var i = 0; i < this.mRowEntries.length; ++i)
	{
		var entry = this.mRowEntries[i];
		entry.el.unbindTooltip();
		entry.el.off('.qol');
	}
	this.mRowEntries = [];

	for (var c = 0; c < this.mColumns.length; ++c)
	{
		this.mColumns[c].el.off('.qol');
		this.mColumns[c].el.remove();
	}
	this.mColumns = [];

	var wasHovered = (this.mHoveredColCount > 0);
	this.mHoveredColCount = 0;
	if (wasHovered && _notifyLeave === true && this.mCallbacks && this.mCallbacks.onListMouseLeave)
	{
		this.mCallbacks.onListMouseLeave();
	}
};

QoL_ActionList.prototype.setData = function( _data )
{
	if (this.mContainer === null || _data === null || _data === undefined)
		return;

	var cols = jQuery.isArray(_data.columns) ? _data.columns : [];
	if (cols.length === 0)
	{
		this.hide();
		return;
	}

	this.destroyColumns(true);
	this.mOpacity = (_data.opacity !== undefined && _data.opacity !== null) ? _data.opacity : 1.0;
	this.mHorizontal = (QoLCollection.HideTurnOrderBar === true);
	this.mFocus = null;

	var self = this;
	for (var c = 0; c < cols.length; ++c)
	{
		var colData = cols[c];
		var targets = jQuery.isArray(colData.targets) ? colData.targets : [];
		if (targets.length === 0)
			continue;

		var colEl = $('<div class="qol-sb-col"/>');
		if (this.mHorizontal)
			colEl.addClass('qol-sb-horizontal');
		colEl.css('opacity', this.mOpacity);
		var body = $('<div class="qol-sb-col-body"/>');
		colEl.append(body);

		var buttons = [];
		for (var i = 0; i < targets.length; ++i)
		{
			var t = targets[i];
			var btn = this.createTargetButton(t);
			if (i > 0)
				btn.addClass('qol-sb-target-spaced');
			body.append(btn);
			buttons.push(btn);
			this.mRowEntries.push({
				rowKey: t.rowKey,
				targetId: t.targetId,
				skillId: t.skillId,
				el: btn,
				data: t
			});
		}

		colEl.on('mouseenter.qol', function()
		{
			self.mHoveredColCount += 1;
			if (self.mHoveredColCount === 1)
				self.mCallbacks.onListMouseEnter();
		});

		colEl.on('mouseleave.qol', function()
		{
			self.mHoveredColCount = Math.max(0, self.mHoveredColCount - 1);
			if (self.mHoveredColCount === 0)
				self.mCallbacks.onListMouseLeave();
		});

		colEl.on('mousedown.qol', function( _event )
		{
			_event.stopPropagation();
		});

		colEl.on('contextmenu.qol', function( _event )
		{
			_event.preventDefault();
			_event.stopPropagation();
			QoLCollection.hideTooltip();
			self.mHoveredColCount = 0;
			self.mCallbacks.onListMouseLeave();
			return false;
		});

		this.mContainer.append(colEl);
		this.mColumns.push({
			skillId: colData.skillId,
			el: colEl,
			body: body,
			buttons: buttons,
			rect: null
		});
	}

	this.layoutColumns();
};

QoL_ActionList.prototype.scheduleLayout = function()
{
	if (this.mColumns.length === 0)
		return;

	var self = this;
	if (this.mLayoutTimer !== null)
		clearTimeout(this.mLayoutTimer);

	this.mLayoutTimer = setTimeout(function()
	{
		self.mLayoutTimer = null;
		self.layoutColumns();
	}, 45);
};

// Anchor each target list column directly above its corresponding skill button
// in the bottom Turn Sequence Bar skill bar.
QoL_ActionList.prototype.layoutColumns = function()
{
	if (this.mContainer === null || this.mColumns.length === 0)
		return;

	var viewW = this.mContainer.width();
	var viewH = this.mContainer.height();
	if (viewW <= 0 || viewH <= 0)
		return;

	var skillsContainer = $('.tactical-screen .turnsequencebar-module .skills-container');
	if (skillsContainer.length === 0 || skillsContainer.hasClass('display-none'))
	{
		for (var h = 0; h < this.mColumns.length; ++h)
		{
			this.mColumns[h].el.css('visibility', 'hidden');
			this.mColumns[h].rect = null;
		}
		this.scheduleLayout();
		return;
	}

	var slotMap = {};
	var colTopByBucket = {};
	skillsContainer.find('.l-skill').each(function()
	{
		var lSkill = $(this);
		var skillDiv = lSkill.find('.skill:first');
		var sData = skillDiv.data('skill');
		if (sData === undefined || sData === null || !sData.skillId)
			return;

		var off = lSkill.offset();
		if (off === undefined || off === null)
			return;

		var w = lSkill.outerWidth() || 42;
		var h = lSkill.outerHeight() || 47;
		var bucket = Math.round(off.left / 12);
		if (!(bucket in colTopByBucket) || off.top < colTopByBucket[bucket])
			colTopByBucket[bucket] = off.top;

		slotMap[sData.skillId] = {
			left: off.left,
			top: off.top,
			width: w,
			height: h,
			bucket: bucket
		};
	});

	var horizontal = this.mHorizontal || (QoLCollection.HideTurnOrderBar === true);
	var anyUnmatched = false;
	var placedStackTopByBucket = {};
	var maxColH = Math.max(120, Math.round(viewH * 0.42));

	for (var i = 0; i < this.mColumns.length; ++i)
	{
		var col = this.mColumns[i];
		var slot = slotMap[col.skillId];
		if (slot === undefined)
		{
			col.el.css('visibility', 'hidden');
			col.rect = null;
			anyUnmatched = true;
			continue;
		}

		col.el.toggleClass('qol-sb-horizontal', horizontal);

		if (horizontal)
		{
			var availRight = Math.max(80, viewW - Math.round(slot.left + slot.width + 10));
			col.body.css({
				'max-height': '',
				'max-width': availRight + 'px'
			});
			col.el.css('visibility', 'visible');

			var rowW = col.el.outerWidth() || 44;
			var rowH = col.el.outerHeight() || 38;
			var rowLeft = Math.round(slot.left + slot.width + 6);
			var rowTop = Math.round(slot.top + (slot.height - rowH) * 0.5);
			if (rowTop < 6)
				rowTop = 6;
			else if (rowTop + rowH > viewH - 4)
				rowTop = Math.max(6, viewH - rowH - 4);
			if (rowLeft + rowW > viewW - 4)
				rowLeft = Math.max(4, viewW - rowW - 4);

			col.el.css({
				left: rowLeft + 'px',
				top: rowTop + 'px'
			});

			col.rect = {
				left: rowLeft,
				top: rowTop,
				width: rowW,
				height: rowH
			};
			continue;
		}

		col.body.css({
			'max-width': '',
			'max-height': maxColH + 'px'
		});
		col.el.css('visibility', 'visible');

		var colW = col.el.outerWidth() || 40;
		var colH = col.el.outerHeight() || 44;

		// Anchor cleanly above the highest skill icon in this column (avoiding covering a 2nd-row skill)
		var anchorTop = colTopByBucket[slot.bucket];
		if (slot.bucket in placedStackTopByBucket)
		{
			anchorTop = placedStackTopByBucket[slot.bucket];
		}

		var left = Math.round(slot.left + (slot.width - colW) / 2);
		var top = Math.round(anchorTop - colH - 4);
		if (top < 6)
			top = 6;
		if (left < 4)
			left = 4;
		else if (left + colW > viewW - 4)
			left = Math.max(4, viewW - colW - 4);

		placedStackTopByBucket[slot.bucket] = top;

		col.el.css({
			left: left + 'px',
			top: top + 'px'
		});

		col.rect = {
			left: left,
			top: top,
			width: colW,
			height: colH
		};
	}

	if (anyUnmatched)
	{
		this.scheduleLayout();
	}

	QoLCollection.repositionActiveTooltip();
};

// ---- Battlefield Target Focus Highlighting ----

QoL_ActionList.prototype.setTargetFocus = function( _focus )
{
	this.mFocus = _focus || null;

	if (_focus === null || _focus === undefined)
	{
		for (var i = 0; i < this.mRowEntries.length; ++i)
		{
			this.mRowEntries[i].el
				.removeClass('qol-al-row-dimmed')
				.removeClass('qol-al-row-target-match')
				.removeClass('qol-al-row-active');
		}
		return;
	}

	var targetId = _focus.targetId;
	var activeRowKey = _focus.activeRowKey;

	for (var j = 0; j < this.mRowEntries.length; ++j)
	{
		var entry = this.mRowEntries[j];
		if (entry.targetId === targetId)
		{
			entry.el.removeClass('qol-al-row-dimmed');
			entry.el.addClass('qol-al-row-target-match');
			if (entry.rowKey === activeRowKey)
				entry.el.addClass('qol-al-row-active');
			else
				entry.el.removeClass('qol-al-row-active');
		}
		else
		{
			entry.el.addClass('qol-al-row-dimmed');
			entry.el.removeClass('qol-al-row-target-match');
			entry.el.removeClass('qol-al-row-active');
		}
	}
};

QoL_ActionList.prototype.hide = function()
{
	this.destroyColumns();
	this.mFocus = null;
};
