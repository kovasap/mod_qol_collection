"use strict";

// Renders compact backgroundless square armor + health bars directly above each
// character's morale flag on the tactical map, with:
//   - Blinking damage preview segments on armor & health bars
//   - Outer-side injury icon(s) away from character facing
//   - Subtle animated bleeding drip effect on the health bar
//   - Optional Turn Order Number above the bars matching Turn Order Numbers mod style
var QoL_MoraleBars = function()
{
	this.mContainer = null;
	this.mItems = {};
};

QoL_MoraleBars.prototype.create = function( _parentDiv )
{
	this.mContainer = $('<div class="qol-morale-bars-overlay"/>');
	_parentDiv.append(this.mContainer);
};

QoL_MoraleBars.prototype.destroy = function()
{
	this.clear();
	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
};

QoL_MoraleBars.prototype.getContainerCenter = function()
{
	var w = this.mContainer !== null ? this.mContainer.width() : 0;
	var h = this.mContainer !== null ? this.mContainer.height() : 0;
	if (!w || w <= 0)
		w = $(window).width() || 1280;
	if (!h || h <= 0)
		h = $(window).height() || 720;
	return { x: w / 2, y: h / 2 };
};

QoL_MoraleBars.prototype.computeSquareMetrics = function( _rawSize )
{
	var s = (_rawSize !== undefined && _rawSize !== null && _rawSize > 0) ? _rawSize : 30;
	var gap = (s >= 18) ? 1 : 0;
	var barH = Math.max(4, Math.floor((s - gap * 2) / 3));
	var sq = barH * 3 + gap * 2;
	var iconSize = Math.max(11, Math.round(barH * 1.45));
	return {
		sq: sq,
		barH: barH,
		gap: gap,
		iconSize: iconSize
	};
};

QoL_MoraleBars.prototype.createEntry = function( _id )
{
	var root = $('<div class="qol-mb-root"/>');

	var turnNum = $('<div class="qol-mb-turn-order"/>');

	var headTrack = $('<div class="qol-mb-track qol-mb-head-track"/>');
	var headFill = $('<div class="qol-mb-fill qol-mb-head-fill"/>');
	var headDmg = $('<div class="qol-mb-dmg-preview qol-mb-armor-dmg"/>');
	headTrack.append(headFill);
	headTrack.append(headDmg);

	var bodyTrack = $('<div class="qol-mb-track qol-mb-body-track"/>');
	var bodyFill = $('<div class="qol-mb-fill qol-mb-body-fill"/>');
	var bodyDmg = $('<div class="qol-mb-dmg-preview qol-mb-armor-dmg"/>');
	bodyTrack.append(bodyFill);
	bodyTrack.append(bodyDmg);

	var hpTrack = $('<div class="qol-mb-track qol-mb-hp-track"/>');
	var hpFill = $('<div class="qol-mb-fill qol-mb-hp-fill"/>');
	var hpDmg = $('<div class="qol-mb-dmg-preview qol-mb-hp-dmg"/>');
	var bleedLayer = $('<div class="qol-mb-bleed-layer"/>');
	bleedLayer.append($('<div class="qol-mb-drip qol-mb-drip-1"/>'));
	bleedLayer.append($('<div class="qol-mb-drip qol-mb-drip-2"/>'));
	bleedLayer.append($('<div class="qol-mb-drip qol-mb-drip-3"/>'));
	hpTrack.append(hpFill);
	hpTrack.append(hpDmg);
	hpTrack.append(bleedLayer);

	var injuries = $('<div class="qol-mb-injuries"/>');

	root.append(turnNum);
	root.append(headTrack);
	root.append(bodyTrack);
	root.append(hpTrack);
	root.append(injuries);

	this.mContainer.append(root);

	var entry = {
		id: _id,
		root: root,
		turnNum: turnNum,
		headTrack: headTrack,
		headFill: headFill,
		headDmgEl: headDmg,
		bodyTrack: bodyTrack,
		bodyFill: bodyFill,
		bodyDmgEl: bodyDmg,
		hpTrack: hpTrack,
		hpFill: hpFill,
		hpDmgEl: hpDmg,
		bleedLayer: bleedLayer,
		injuries: injuries,
		injurySig: '',
		lastSq: -1,
		lastIconSize: -1,
		headPct: 0,
		bodyPct: 0,
		hpPct: 0,
		headDmg: 0,
		bodyDmg: 0,
		hpDmg: 0,
		hpLethal: false,
		isBleeding: false,
		opacity: 0.30
	};
	this.mItems[_id] = entry;
	return entry;
};

QoL_MoraleBars.prototype.removeEntry = function( _id )
{
	var entry = this.mItems[_id];
	if (entry === undefined)
		return;

	entry.root.remove();
	delete this.mItems[_id];
};

QoL_MoraleBars.prototype.applyBarPixels = function( _fillEl, _dmgEl, _sq, _barH, _curPct, _dmgFrac, _isLethal, _opacity )
{
	var fillW = (_curPct > 0) ? Math.max(1, Math.round(_sq * _curPct)) : 0;
	if (fillW > _sq)
		fillW = _sq;

	if (fillW > 0)
	{
		_fillEl.css({
			display: 'block',
			width: fillW + 'px',
			height: _barH + 'px',
			opacity: _opacity
		});
	}
	else
	{
		_fillEl.css({
			display: 'none',
			width: '0px',
			height: _barH + 'px',
			opacity: 0
		});
	}

	if (fillW > 0 && (_isLethal || _dmgFrac > 0.005))
	{
		var dmgW = _isLethal ? fillW : Math.round(_sq * _dmgFrac);
		if (dmgW < 2)
			dmgW = Math.min(fillW, 2);
		if (dmgW > fillW)
			dmgW = fillW;

		var leftPx = fillW - dmgW;
		_dmgEl.css({
			display: 'block',
			left: leftPx + 'px',
			width: dmgW + 'px',
			height: _barH + 'px'
		});
		_dmgEl.addClass('qol-mb-dmg-blinking');
	}
	else
	{
		_dmgEl.removeClass('qol-mb-dmg-blinking');
		_dmgEl.css({
			display: 'none',
			width: '0px'
		});
	}

	return fillW;
};

QoL_MoraleBars.prototype.layoutEntry = function( _entry, _x, _y, _rawSize, _turnFontPx, _centerX, _centerY )
{
	var m = this.computeSquareMetrics(_rawSize);
	var sizeChanged = (_entry.lastSq !== m.sq);

	if (sizeChanged)
	{
		_entry.lastSq = m.sq;
		_entry.root.css({
			width: m.sq + 'px',
			height: m.sq + 'px'
		});
		_entry.headTrack.css({
			top: '0px',
			width: m.sq + 'px',
			height: m.barH + 'px'
		});
		_entry.bodyTrack.css({
			top: (m.barH + m.gap) + 'px',
			width: m.sq + 'px',
			height: m.barH + 'px'
		});
		_entry.hpTrack.css({
			top: ((m.barH + m.gap) * 2) + 'px',
			width: m.sq + 'px',
			height: m.barH + 'px'
		});
	}

	// Always keep explicit pixel widths synchronized with current square size
	this.applyBarPixels(_entry.headFill, _entry.headDmgEl, m.sq, m.barH, _entry.headPct, _entry.headDmg, false, _entry.opacity);
	this.applyBarPixels(_entry.bodyFill, _entry.bodyDmgEl, m.sq, m.barH, _entry.bodyPct, _entry.bodyDmg, false, _entry.opacity);
	var hpFillW = this.applyBarPixels(_entry.hpFill, _entry.hpDmgEl, m.sq, m.barH, _entry.hpPct, _entry.hpDmg, _entry.hpLethal, _entry.opacity);

	if (_entry.isBleeding && hpFillW > 0)
	{
		var dripOpacity = Math.min(0.85, Math.max(_entry.opacity, _entry.opacity * 1.85));
		_entry.bleedLayer.addClass('qol-mb-bleeding-active');
		_entry.bleedLayer.css({
			width: hpFillW + 'px',
			height: m.barH + 'px',
			opacity: dripOpacity
		});
	}
	else
	{
		_entry.bleedLayer.removeClass('qol-mb-bleeding-active');
	}

	if (_entry.lastIconSize !== m.iconSize)
	{
		_entry.lastIconSize = m.iconSize;
		_entry.injuries.find('.qol-mb-injury-icon').css({
			width: m.iconSize + 'px',
			height: m.iconSize + 'px'
		});
	}

	if (_turnFontPx !== undefined && _turnFontPx !== null && _turnFontPx > 0)
	{
		_entry.turnNum.css('font-size', Math.round(_turnFontPx) + 'px');
	}

	var left = Math.round(_centerX + _x - m.sq / 2);
	var top = Math.round(_centerY + _y - m.sq);
	_entry.root.css({
		left: left + 'px',
		top: top + 'px'
	});
};

QoL_MoraleBars.prototype.setEntries = function( _entries )
{
	if (this.mContainer === null || !jQuery.isArray(_entries))
		return;

	var center = this.getContainerCenter();
	var keep = {};

	for (var i = 0; i < _entries.length; ++i)
	{
		var data = _entries[i];
		keep[data.id] = true;

		var entry = this.mItems[data.id];
		if (entry === undefined)
			entry = this.createEntry(data.id);

		var opacity = (data.opacity !== undefined && data.opacity !== null) ? data.opacity : 0.30;
		entry.opacity = opacity;
		entry.headPct = (data.headPct > 0) ? Math.min(1, Math.max(0, data.headPct)) : 0;
		entry.bodyPct = (data.bodyPct > 0) ? Math.min(1, Math.max(0, data.bodyPct)) : 0;
		entry.hpPct = (data.hpPct > 0) ? Math.min(1, Math.max(0, data.hpPct)) : 0;
		entry.headDmg = (data.headDmg > 0) ? Math.min(1, Math.max(0, data.headDmg)) : 0;
		entry.bodyDmg = (data.bodyDmg > 0) ? Math.min(1, Math.max(0, data.bodyDmg)) : 0;
		entry.hpDmg = (data.hpDmg > 0) ? Math.min(1, Math.max(0, data.hpDmg)) : 0;
		entry.hpLethal = (data.hpLethal === true);
		entry.isBleeding = (data.isBleeding === true && entry.hpPct > 0);

		// Optional Turn Order Number above the bars (matching Turn Order Numbers mod)
		var turnOrder = (data.turnOrder !== undefined && data.turnOrder !== null) ? data.turnOrder : 0;
		if (turnOrder > 0)
		{
			var turnText = '' + turnOrder + (data.waited === true ? '*' : '');
			entry.turnNum
				.text(turnText)
				.toggleClass('qol-mb-turn-ally', data.isAllied === true)
				.toggleClass('qol-mb-turn-enemy', data.isAllied !== true)
				.css('display', 'block');
		}
		else
		{
			entry.turnNum.css('display', 'none');
		}

		// Injury icon(s) placed next to the health bar, away from where the character is facing
		var facingRight = (data.facingRight === true);
		entry.injuries.toggleClass('qol-mb-injuries-left', facingRight);
		entry.injuries.toggleClass('qol-mb-injuries-right', !facingRight);

		var icons = jQuery.isArray(data.injuryIcons) ? data.injuryIcons : [];
		var sig = icons.join('|');
		if (entry.injurySig !== sig)
		{
			entry.injurySig = sig;
			entry.injuries.empty();
			if (icons.length > 0)
			{
				var m = this.computeSquareMetrics(data.size);
				entry.lastIconSize = m.iconSize;
				for (var j = 0; j < icons.length; ++j)
				{
					var img = $('<img class="qol-mb-injury-icon"/>')
						.attr('src', Path.GFX + icons[j])
						.css({
							width: m.iconSize + 'px',
							height: m.iconSize + 'px'
						});
					if (j > 0)
						img.addClass('qol-mb-injury-spaced');
					entry.injuries.append(img);
				}
			}
		}

		if (icons.length > 0)
		{
			var iconOpacity = Math.min(1.0, Math.max(opacity, opacity * 1.65));
			entry.injuries.css({
				display: 'flex',
				opacity: iconOpacity
			});
		}
		else
		{
			entry.injuries.css('display', 'none');
		}

		this.layoutEntry(entry, data.x, data.y, data.size, data.turnFontPx, center.x, center.y);
	}

	var self = this;
	Object.keys(this.mItems).forEach(function( _id )
	{
		if (!(_id in keep))
			self.removeEntry(_id);
	});
};

QoL_MoraleBars.prototype.updatePositions = function( _positions )
{
	if (this.mContainer === null || !jQuery.isArray(_positions))
		return;

	var center = this.getContainerCenter();

	for (var i = 0; i < _positions.length; ++i)
	{
		var p = _positions[i];
		var entry = this.mItems[p.id];
		if (entry !== undefined)
		{
			this.layoutEntry(entry, p.x, p.y, p.size, p.turnFontPx, center.x, center.y);
		}
	}
};

QoL_MoraleBars.prototype.clear = function()
{
	var self = this;
	Object.keys(this.mItems).forEach(function( _id )
	{
		self.removeEntry(_id);
	});
};
