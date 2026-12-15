"use strict";

// Renders curved parenthesis-style health & armor arcs flanking every visible character:
//   - Front parenthesis (direction the character is facing): Head Armor on the top half,
//     a small gap in the middle, then Body Armor on the bottom half.
//   - Back parenthesis (behind the character): Health bar, with an active Nine Lives icon
//     at its base (until triggered) and temporary injury/bleeding icons stacked upward on
//     the inside of the health curve between the bar and the character.
//   - Fixed-capacity tracking (default 120 per full bar & per inner dot):
//       * 1..120 -> 0 dots, outer bar partially/fully filled (value / 120)
//       * 121..240 -> 1 inner dot (worth 120) + outer bar (value - 120) / 120, etc.
//       * Losing 120 removes a dot and resets the outer bar to full.
//   - Low values (<= 20) replace that bar with a plain compact number (red for HP,
//     grey for armor, no black outline); depleted armor that started > 0 shows a grey "-".
//   - Active damage-reduction abilities or passives add a yellow glowing outline to the
//     protected bar(s).
//   - Hovering attacks highlights removed HP in solid yellow and removed armor in blinking white
//     (across both the outer arc and any overflow dots that would be lost).
var QoL_MoraleBars = function( _onRequestSync )
{
	this.mContainer = null;
	this.mOnRequestSync = (typeof _onRequestSync === 'function') ? _onRequestSync : null;
	this.mItems = {};
	this.mItemCount = 0;
	this.mSyncRequested = false;
};

QoL_MoraleBars.SVG_NS = 'http://www.w3.org/2000/svg';
QoL_MoraleBars.ARC_R = 66.0;
QoL_MoraleBars.LEFT_CX = 76.0;
QoL_MoraleBars.RIGHT_CX = 24.0;
QoL_MoraleBars.ARC_CY = 50.0;
QoL_MoraleBars.HALF_SPAN_DEG = 35.0; // Total vertical parenthesis span = 70 deg
QoL_MoraleBars.STROKE_W = 5.2;

QoL_MoraleBars.prototype.create = function( _parentDiv )
{
	this.mContainer = $('<div class="qol-morale-bars-overlay no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: '100%',
		height: '100%',
		'pointer-events': 'none'
	});
	// Prepend into TacticalScreen container so tactical HUD panels and tooltips draw above it.
	_parentDiv.prepend(this.mContainer);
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

QoL_MoraleBars.prototype.makeSvgEl = function( _tag, _attrs )
{
	var el = document.createElementNS(QoL_MoraleBars.SVG_NS, _tag);
	if (_attrs)
	{
		var keys = Object.keys(_attrs);
		for (var i = 0; i < keys.length; ++i)
		{
			el.setAttribute(keys[i], '' + _attrs[keys[i]]);
		}
	}
	return el;
};

// Computes (x, y) in 0..100 viewBox space along the left '(' or right ')' circular arc.
// _frac = 0 is the bottom tip, _frac = 0.5 is the middle apex, _frac = 1 is the top tip.
QoL_MoraleBars.prototype.arcPoint = function( _isLeft, _r, _frac )
{
	var half = QoL_MoraleBars.HALF_SPAN_DEG;
	var span = half * 2.0;
	var deg = _isLeft ? ((180.0 - half) + _frac * span) : (half - _frac * span);
	var rad = deg * Math.PI / 180.0;
	var cx = _isLeft ? QoL_MoraleBars.LEFT_CX : QoL_MoraleBars.RIGHT_CX;
	return {
		x: cx + _r * Math.cos(rad),
		y: QoL_MoraleBars.ARC_CY + _r * Math.sin(rad)
	};
};

// Builds an SVG arc path string from _fracStart to _fracEnd (bottom-to-top) at radius _r.
QoL_MoraleBars.prototype.arcPath = function( _isLeft, _r, _fracStart, _fracEnd )
{
	var f0 = Math.max(0.0, Math.min(1.0, _fracStart));
	var f1 = Math.max(0.0, Math.min(1.0, _fracEnd));
	if (f1 - f0 < 0.004)
		f1 = Math.min(1.0, f0 + 0.004);
	var p0 = this.arcPoint(_isLeft, _r, f0);
	var p1 = this.arcPoint(_isLeft, _r, f1);
	var sweep = _isLeft ? 1 : 0;
	return 'M ' + p0.x.toFixed(2) + ' ' + p0.y.toFixed(2)
		+ ' A ' + _r.toFixed(2) + ' ' + _r.toFixed(2) + ' 0 0 ' + sweep + ' '
		+ p1.x.toFixed(2) + ' ' + p1.y.toFixed(2);
};

// Splits a total value into (dots * capacity) + barVal, where barVal is in 1..capacity.
QoL_MoraleBars.prototype.splitCapacity = function( _value, _capacity )
{
	var cap = Math.max(10, _capacity || 120);
	var v = Math.max(0, Math.round(_value));
	if (v <= 0)
		return { dots: 0, barVal: 0, cap: cap };
	var dots = Math.floor((v - 1) / cap);
	var barVal = v - dots * cap;
	return { dots: dots, barVal: barVal, cap: cap };
};

QoL_MoraleBars.prototype.createEntry = function( _id )
{
	var root = $('<div class="qol-mb-root no-pointer-events"/>').css({
		position: 'absolute',
		display: 'block',
		overflow: 'visible',
		'pointer-events': 'none'
	});

	var turnNum = $('<div class="qol-mb-turn-order no-pointer-events"/>').css('pointer-events', 'none');

	var svgHost = $('<div class="qol-mb-svg-host no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: '100%',
		height: '100%',
		overflow: 'visible',
		'pointer-events': 'none'
	});

	var labelsLayer = $('<div class="qol-mb-labels-layer no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: '100%',
		height: '100%',
		overflow: 'visible',
		'pointer-events': 'none'
	});

	var nineLivesWrap = $('<div class="qol-mb-ninelives-wrap no-pointer-events"/>').css({
		position: 'absolute',
		display: 'none',
		overflow: 'visible',
		'pointer-events': 'none'
	});

	var sideCol = $('<div class="qol-mb-side-col no-pointer-events"/>').css({
		position: 'absolute',
		display: 'none',
		overflow: 'visible',
		'pointer-events': 'none'
	});

	root.append(turnNum);
	root.append(svgHost);
	root.append(labelsLayer);
	root.append(nineLivesWrap);
	root.append(sideCol);

	this.mContainer.append(root);

	var entry = {
		id: _id,
		root: root,
		turnNum: turnNum,
		svgHost: svgHost,
		labelsLayer: labelsLayer,
		nineLivesWrap: nineLivesWrap,
		sideCol: sideCol,
		svgSig: '',
		nineLivesSig: '',
		sideSig: '',
		facingRight: true,
		hp: 0,
		capacity: 120,
		headArmor: 0,
		bodyArmor: 0,
		hadHeadArmor: false,
		hadBodyArmor: false,
		headDmgAbs: 0,
		bodyDmgAbs: 0,
		hpDmgAbs: 0,
		hpLethal: false,
		drHead: false,
		drBody: false,
		drHp: false,
		nineLivesIcon: '',
		sideIcons: [],
		opacity: 0.95,
		lastRawSize: null,
		lastBoxSize: 0,
		lastTurnFontPx: 0,
		lastLeft: null,
		lastTop: null
	};
	this.mItems[_id] = entry;
	this.mItemCount += 1;
	return entry;
};

QoL_MoraleBars.prototype.removeEntry = function( _id )
{
	var entry = this.mItems[_id];
	if (entry === undefined)
		return;

	entry.root.remove();
	delete this.mItems[_id];
	this.mItemCount = Math.max(0, this.mItemCount - 1);
};

// Appends one curved bar section (track, optional yellow DR glow, dark backing, colored arc,
// damage preview arc, and inner 120-unit overflow dots) onto _svg, or adds a compact plain
// number / "-" onto _labelsLayer when remaining value <= 20 (or broken armor == 0).
QoL_MoraleBars.prototype.renderArcSection = function( _svg, _labelsLayer, _opts )
{
	var value = Math.max(0, Math.round(_opts.value));
	var hadBefore = (_opts.hadBefore === true);
	var isLeft = (_opts.isLeft === true);
	var fStart = _opts.fracStart;
	var fEnd = _opts.fracEnd;
	var fSpan = fEnd - fStart;
	var r = QoL_MoraleBars.ARC_R;
	var strokeW = QoL_MoraleBars.STROKE_W;
	var boxSize = _opts.boxSize;

	// Nothing to show if never had armor and currently 0
	if (value <= 0 && !hadBefore)
		return 0;

	// Low value (<= 20) or broken armor ("-") rendered as a plain compact number/dash
	if (value <= 20)
	{
		var midPt = this.arcPoint(isLeft, r, (fStart + fEnd) * 0.5);
		var pxX = (midPt.x / 100.0) * boxSize;
		var pxY = (midPt.y / 100.0) * boxSize;
		var fontPx = Math.max(9, Math.round(boxSize * 0.115));
		var isFullRemoval = (value > 0) && (_opts.isLethal === true || _opts.dmgAbs >= value - 0.05);
		var labelText = (value > 0) ? ('' + value) : '-';
		var labelColor = _opts.fillColor;
		var blinkLabel = false;
		if (isFullRemoval)
		{
			labelColor = _opts.dmgColor;
			blinkLabel = (_opts.blinkDmg === true);
		}

		var classes = 'qol-mb-low-hp-num no-pointer-events' + (blinkLabel ? ' qol-mb-dmg-blinking' : '');
		if (_opts.hasDR && value > 0)
			classes += ' qol-mb-dr-num-glow';

		var labelW = Math.max(18, Math.round(fontPx * 2.1));
		var labelH = Math.max(10, Math.round(fontPx * 1.1));
		var numEl = $('<div class="' + classes + '"/>')
			.text(labelText)
			.css({
				position: 'absolute',
				left: Math.round(pxX - labelW / 2) + 'px',
				top: Math.round(pxY - labelH / 2) + 'px',
				width: labelW + 'px',
				height: labelH + 'px',
				'line-height': labelH + 'px',
				'font-size': fontPx + 'px',
				color: labelColor,
				opacity: blinkLabel ? 1.0 : _opts.opacity,
				'pointer-events': 'none'
			});
		_labelsLayer.append(numEl);
		return 0;
	}

	var split = this.splitCapacity(value, _opts.capacity);
	var fillFrac = split.barVal / split.cap;
	var fillEnd = fStart + fSpan * fillFrac;

	// 1. Subtle empty track showing the 120-unit full bar bounds
	var trackD = this.arcPath(isLeft, r, fStart, fEnd);
	_svg.appendChild(this.makeSvgEl('path', {
		d: trackD,
		fill: 'none',
		stroke: 'rgba(14, 11, 9, 0.36)',
		'stroke-width': (strokeW * 0.56).toFixed(2),
		'stroke-linecap': 'round'
	}));

	var activeD = this.arcPath(isLeft, r, fStart, fillEnd);

	// 2. Yellow glowing outline when damage reduction is active on this bar
	if (_opts.hasDR)
	{
		_svg.appendChild(this.makeSvgEl('path', {
			d: activeD,
			fill: 'none',
			stroke: '#ffcc22',
			'stroke-opacity': '0.32',
			'stroke-width': (strokeW + 8.4).toFixed(2),
			'stroke-linecap': 'round'
		}));
		_svg.appendChild(this.makeSvgEl('path', {
			d: activeD,
			fill: 'none',
			stroke: '#ffe04a',
			'stroke-opacity': '0.66',
			'stroke-width': (strokeW + 4.8).toFixed(2),
			'stroke-linecap': 'round'
		}));
		_svg.appendChild(this.makeSvgEl('path', {
			d: activeD,
			fill: 'none',
			stroke: '#fff380',
			'stroke-opacity': '0.96',
			'stroke-width': (strokeW + 2.4).toFixed(2),
			'stroke-linecap': 'round'
		}));
	}
	else
	{
		// Subtle dark hairline outline so arcs remain crisp on light terrain
		_svg.appendChild(this.makeSvgEl('path', {
			d: activeD,
			fill: 'none',
			stroke: 'rgba(0, 0, 0, 0.62)',
			'stroke-width': (strokeW + 1.8).toFixed(2),
			'stroke-linecap': 'round'
		}));
	}

	// 3. Main filled curved bar
	_svg.appendChild(this.makeSvgEl('path', {
		d: activeD,
		fill: 'none',
		stroke: _opts.fillColor,
		'stroke-width': strokeW.toFixed(2),
		'stroke-linecap': 'round'
	}));

	// 4. Damage preview along the outer arc and any overflow dots that would be lost
	var hasDmg = (_opts.isLethal === true || _opts.dmgAbs > 0.05);
	var lostDots = 0;
	if (hasDmg)
	{
		var afterVal = (_opts.isLethal === true) ? 0 : Math.max(0, value - _opts.dmgAbs);
		var afterSplit = this.splitCapacity(afterVal, split.cap);
		var previewStart;
		if (afterVal <= 0 || afterSplit.dots < split.dots)
		{
			previewStart = fStart;
			lostDots = split.dots - afterSplit.dots;
		}
		else
		{
			previewStart = fStart + fSpan * (afterSplit.barVal / split.cap);
		}

		if (fillEnd > previewStart + 0.002)
		{
			var dmgD = this.arcPath(isLeft, r, previewStart, fillEnd);
			var dmgPath = this.makeSvgEl('path', {
				d: dmgD,
				fill: 'none',
				stroke: _opts.dmgColor,
				'stroke-width': (strokeW + 0.4).toFixed(2),
				'stroke-linecap': 'round'
			});
			if (_opts.blinkDmg)
				dmgPath.setAttribute('class', 'qol-mb-dmg-blinking');
			_svg.appendChild(dmgPath);
		}
	}

	// 5. Inner overflow dots (each worth 120) curving inside the parenthesis bar
	if (split.dots > 0)
	{
		var dotR = r - 8.5;
		var pad = Math.min(0.11, fSpan * 0.16);
		var avail = Math.max(0.05, fSpan - pad * 2.0);
		var step = (split.dots === 1) ? 0 : Math.min(0.115, avail / (split.dots - 1));
		var dotRadius = (split.dots > 5) ? 2.1 : 2.6;

		for (var dIdx = 0; dIdx < split.dots; ++dIdx)
		{
			var dFrac;
			if (split.dots === 1)
				dFrac = (fStart + fEnd) * 0.5;
			else
				dFrac = fStart + pad + dIdx * step;

			var dp = this.arcPoint(isLeft, dotR, dFrac);
			var isLostDot = (hasDmg && dIdx >= split.dots - lostDots);
			var dotEl = this.makeSvgEl('circle', {
				cx: dp.x.toFixed(2),
				cy: dp.y.toFixed(2),
				r: dotRadius.toFixed(2),
				fill: isLostDot ? _opts.dmgColor : _opts.dotColor,
				stroke: _opts.hasDR ? '#ffe04a' : 'rgba(0, 0, 0, 0.72)',
				'stroke-width': _opts.hasDR ? '1.15' : '0.85'
			});
			if (isLostDot && _opts.blinkDmg)
				dotEl.setAttribute('class', 'qol-mb-dmg-blinking');
			_svg.appendChild(dotEl);
		}
	}

	return split.dots;
};

QoL_MoraleBars.prototype.renderNineLives = function( _entry, _hpIsLeft, _boxSize )
{
	var icon = _entry.nineLivesIcon || '';
	if (icon === '')
	{
		if (_entry.nineLivesSig !== 'none')
		{
			_entry.nineLivesSig = 'none';
			_entry.nineLivesWrap.empty();
			_entry.nineLivesWrap.css('display', 'none');
		}
		return false;
	}

	var iconSz = Math.max(12, Math.round(_boxSize * 0.19));
	var basePt = this.arcPoint(_hpIsLeft, QoL_MoraleBars.ARC_R, 0.0);
	var cx = (basePt.x / 100.0) * _boxSize;
	var cy = (basePt.y / 100.0) * _boxSize;
	var sig = icon + '|' + iconSz + '|' + Math.round(_entry.opacity * 100);

	if (_entry.nineLivesSig !== sig)
	{
		_entry.nineLivesSig = sig;
		_entry.nineLivesWrap.empty();
		_entry.nineLivesWrap.append(
			$('<img class="qol-mb-ninelives-icon no-pointer-events"/>')
				.attr('src', Path.GFX + icon)
				.css({
					width: iconSz + 'px',
					height: iconSz + 'px',
					display: 'block',
					'pointer-events': 'none'
				})
		);
	}

	_entry.nineLivesWrap.css({
		display: 'block',
		left: Math.round(cx - iconSz / 2) + 'px',
		top: Math.round(cy - iconSz * 0.35) + 'px',
		width: iconSz + 'px',
		height: iconSz + 'px',
		opacity: _entry.opacity
	});
	return true;
};

// Stacks temporary injury & bleeding icons upward along the inside of the health curve,
// between the health bar (and any overflow dots) and the character.
QoL_MoraleBars.prototype.renderInsideInjuries = function( _entry, _hpIsLeft, _hpDots, _hasNineLives, _boxSize )
{
	var icons = jQuery.isArray(_entry.sideIcons) ? _entry.sideIcons : [];
	if (icons.length === 0)
	{
		if (_entry.sideSig !== 'empty')
		{
			_entry.sideSig = 'empty';
			_entry.sideCol.empty();
			_entry.sideCol.css('display', 'none');
		}
		return;
	}

	var sz = Math.max(13, Math.round(_boxSize * 0.185));
	var gap = 1;
	var colH = icons.length * sz + (icons.length - 1) * gap;
	var sig = icons.join(',') + '|' + sz + '|' + gap + '|' + Math.round(_entry.opacity * 100);

	if (_entry.sideSig !== sig)
	{
		_entry.sideSig = sig;
		_entry.sideCol.empty();

		for (var k = 0; k < icons.length; ++k)
		{
			var topPx = colH - (k + 1) * sz - k * gap;
			var wrap = $('<div class="qol-mb-side-icon-wrap no-pointer-events"/>').css({
				position: 'absolute',
				display: 'block',
				left: '0px',
				top: topPx + 'px',
				width: sz + 'px',
				height: sz + 'px',
				opacity: _entry.opacity,
				'pointer-events': 'none'
			});
			wrap.append($('<img class="qol-mb-side-icon no-pointer-events"/>').attr('src', Path.GFX + icons[k]).css({
				width: sz + 'px',
				height: sz + 'px',
				display: 'block',
				'pointer-events': 'none'
			}));
			_entry.sideCol.append(wrap);
		}
	}

	// Place inside the health bar's concave side, shifting slightly closer to character if dots are present
	var inset = (_hpDots > 0) ? 15.5 : 10.5;
	var innerAnchor = this.arcPoint(_hpIsLeft, QoL_MoraleBars.ARC_R - inset, 0.5);
	var anchorPxX = (innerAnchor.x / 100.0) * _boxSize;
	var colLeft = _hpIsLeft ? Math.round(anchorPxX) : Math.round(anchorPxX - sz);
	var bottomY = Math.round(((_hasNineLives ? 75.0 : 84.0) / 100.0) * _boxSize);

	_entry.sideCol.css({
		display: 'block',
		left: colLeft + 'px',
		top: (bottomY - colH) + 'px',
		width: sz + 'px',
		height: colH + 'px'
	});
};

QoL_MoraleBars.prototype.layoutEntry = function( _entry, _x, _y, _rawSize, _turnFontPx, _centerX, _centerY )
{
	var boxSize = Math.max(42, Math.round((_rawSize !== undefined && _rawSize !== null && _rawSize > 0) ? _rawSize : 92));
	// Direction the character is facing has Armor; back has Health:
	//   facingRight (ally):  front = right (Armor), back = left  (Health)
	//   !facingRight (enemy): front = left  (Armor), back = right (Health)
	var hpIsLeft = _entry.facingRight;
	var armorIsLeft = !_entry.facingRight;

	var svgSig = [
		boxSize,
		_entry.facingRight ? 'R' : 'L',
		_entry.capacity,
		_entry.hp,
		_entry.headArmor,
		_entry.hadHeadArmor ? 'H' : '',
		_entry.bodyArmor,
		_entry.hadBodyArmor ? 'B' : '',
		Math.round(_entry.headDmgAbs * 10),
		Math.round(_entry.bodyDmgAbs * 10),
		Math.round(_entry.hpDmgAbs * 10),
		_entry.hpLethal ? 'K' : '',
		_entry.drHead ? '1' : '0',
		_entry.drBody ? '1' : '0',
		_entry.drHp ? '1' : '0',
		Math.round(_entry.opacity * 100)
	].join('|');

	var hpDots = (_entry.hp > 20) ? this.splitCapacity(_entry.hp, _entry.capacity).dots : 0;

	if (_entry.svgSig !== svgSig)
	{
		_entry.svgSig = svgSig;
		_entry.svgHost.empty();
		_entry.labelsLayer.empty();

		var svg = this.makeSvgEl('svg', {
			viewBox: '0 0 100 100',
			width: boxSize,
			height: boxSize
		});
		svg.style.display = 'block';
		svg.style.overflow = 'visible';
		svg.style.pointerEvents = 'none';
		svg.style.opacity = '' + _entry.opacity;

		// Back parenthesis: Health (full curve)
		hpDots = this.renderArcSection(svg, _entry.labelsLayer, {
			value: _entry.hp,
			hadBefore: true,
			capacity: _entry.capacity,
			isLeft: hpIsLeft,
			fracStart: 0.0,
			fracEnd: 1.0,
			fillColor: '#e62d26',
			dotColor: '#ff3b30',
			dmgColor: '#ffd82b',
			blinkDmg: false,
			dmgAbs: _entry.hpDmgAbs,
			isLethal: _entry.hpLethal,
			hasDR: _entry.drHp,
			opacity: _entry.opacity,
			boxSize: boxSize
		});

		// Front parenthesis top half: Head Armor
		this.renderArcSection(svg, _entry.labelsLayer, {
			value: _entry.headArmor,
			hadBefore: _entry.hadHeadArmor,
			capacity: _entry.capacity,
			isLeft: armorIsLeft,
			fracStart: 0.56,
			fracEnd: 1.0,
			fillColor: '#dce3ec',
			dotColor: '#dce3ec',
			dmgColor: '#ffffff',
			blinkDmg: true,
			dmgAbs: _entry.headDmgAbs,
			isLethal: false,
			hasDR: _entry.drHead,
			opacity: _entry.opacity,
			boxSize: boxSize
		});

		// Front parenthesis bottom half: Body Armor (separated from Head by a clean middle gap)
		this.renderArcSection(svg, _entry.labelsLayer, {
			value: _entry.bodyArmor,
			hadBefore: _entry.hadBodyArmor,
			capacity: _entry.capacity,
			isLeft: armorIsLeft,
			fracStart: 0.0,
			fracEnd: 0.44,
			fillColor: '#9aa5b3',
			dotColor: '#9aa5b3',
			dmgColor: '#ffffff',
			blinkDmg: true,
			dmgAbs: _entry.bodyDmgAbs,
			isLethal: false,
			hasDR: _entry.drBody,
			opacity: _entry.opacity,
			boxSize: boxSize
		});

		_entry.svgHost[0].appendChild(svg);
	}

	_entry.root.css({
		width: boxSize + 'px',
		height: boxSize + 'px'
	});

	var hasNineLives = this.renderNineLives(_entry, hpIsLeft, boxSize);
	this.renderInsideInjuries(_entry, hpIsLeft, hpDots, hasNineLives, boxSize);

	if (_turnFontPx !== undefined && _turnFontPx !== null && _turnFontPx > 0)
	{
		var fontPx = Math.round(_turnFontPx);
		if (_entry.lastTurnFontPx !== fontPx)
		{
			_entry.lastTurnFontPx = fontPx;
			_entry.turnNum.css('font-size', fontPx + 'px');
		}
	}

	_entry.lastRawSize = (_rawSize !== undefined && _rawSize !== null && _rawSize > 0) ? _rawSize : 92;
	_entry.lastBoxSize = boxSize;

	var left = Math.round(_centerX + _x - boxSize / 2);
	var top = Math.round(_centerY + _y - boxSize / 2);
	if (_entry.lastLeft !== left || _entry.lastTop !== top)
	{
		_entry.lastLeft = left;
		_entry.lastTop = top;
		_entry.root.css({
			left: left + 'px',
			top: top + 'px'
		});
	}
};

QoL_MoraleBars.prototype.setEntries = function( _entries )
{
	if (this.mContainer === null || !jQuery.isArray(_entries))
		return;

	this.mSyncRequested = false;
	var center = this.getContainerCenter();
	var keep = {};

	for (var i = 0; i < _entries.length; ++i)
	{
		var data = _entries[i];
		keep[data.id] = true;

		var entry = this.mItems[data.id];
		if (entry === undefined)
			entry = this.createEntry(data.id);

		var opacity = (data.opacity !== undefined && data.opacity !== null) ? data.opacity : 0.95;
		entry.opacity = opacity;
		entry.facingRight = (data.facingRight === true);
		entry.hp = (data.hp !== undefined && data.hp !== null && data.hp > 0) ? data.hp : 0;
		entry.capacity = (data.capacity !== undefined && data.capacity !== null && data.capacity >= 10) ? data.capacity : 120;
		entry.headArmor = (data.headArmor !== undefined && data.headArmor !== null && data.headArmor > 0) ? data.headArmor : 0;
		entry.bodyArmor = (data.bodyArmor !== undefined && data.bodyArmor !== null && data.bodyArmor > 0) ? data.bodyArmor : 0;
		entry.hadHeadArmor = (data.hadHeadArmor === true) || entry.headArmor > 0;
		entry.hadBodyArmor = (data.hadBodyArmor === true) || entry.bodyArmor > 0;
		entry.headDmgAbs = (data.headDmgAbs > 0) ? data.headDmgAbs : 0;
		entry.bodyDmgAbs = (data.bodyDmgAbs > 0) ? data.bodyDmgAbs : 0;
		entry.hpDmgAbs = (data.hpDmgAbs > 0) ? data.hpDmgAbs : 0;
		entry.hpLethal = (data.hpLethal === true);
		entry.drHead = (data.drHead === true);
		entry.drBody = (data.drBody === true);
		entry.drHp = (data.drHp === true);
		entry.nineLivesIcon = (typeof data.nineLivesIcon === 'string') ? data.nineLivesIcon : '';
		entry.sideIcons = jQuery.isArray(data.sideIcons) ? data.sideIcons : [];

		// Optional Turn Order Number centered above the curved bars
		var turnOrder = (data.turnOrder !== undefined && data.turnOrder !== null) ? data.turnOrder : 0;
		if (turnOrder > 0)
		{
			var turnText = '' + turnOrder + (data.waited === true ? '*' : '');
			entry.turnNum
				.text(turnText)
				.toggleClass('qol-mb-turn-ally', data.isAllied === true)
				.toggleClass('qol-mb-turn-enemy', data.isAllied !== true)
				.css({
					display: 'block',
					opacity: opacity
				});
		}
		else
		{
			entry.turnNum.css('display', 'none');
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

	if (_positions.length > 0 && this.mItemCount === 0)
	{
		if (!this.mSyncRequested && this.mOnRequestSync !== null)
		{
			this.mSyncRequested = true;
			this.mOnRequestSync();
		}
		return;
	}

	var center = this.getContainerCenter();

	for (var i = 0; i < _positions.length; ++i)
	{
		var p = _positions[i];
		var entry = this.mItems[p.id];
		if (entry !== undefined)
		{
			var nextFacing = (p.facingRight !== undefined && p.facingRight !== null) ? (p.facingRight === true) : entry.facingRight;
			var nextSize = (p.size !== undefined && p.size !== null && p.size > 0) ? p.size : 92;

			// Fast position-only path during camera pan / character movement when zoom & facing are unchanged
			if (entry.lastRawSize !== null && Math.abs(nextSize - entry.lastRawSize) < 0.05 && entry.facingRight === nextFacing)
			{
				if (p.turnFontPx !== undefined && p.turnFontPx !== null && p.turnFontPx > 0)
				{
					var nextFontPx = Math.round(p.turnFontPx);
					if (entry.lastTurnFontPx !== nextFontPx)
					{
						entry.lastTurnFontPx = nextFontPx;
						entry.turnNum.css('font-size', nextFontPx + 'px');
					}
				}
				var left = Math.round(center.x + p.x - entry.lastBoxSize / 2);
				var top = Math.round(center.y + p.y - entry.lastBoxSize / 2);
				if (entry.lastLeft !== left || entry.lastTop !== top)
				{
					entry.lastLeft = left;
					entry.lastTop = top;
					entry.root.css({
						left: left + 'px',
						top: top + 'px'
					});
				}
			}
			else
			{
				entry.facingRight = nextFacing;
				this.layoutEntry(entry, p.x, p.y, nextSize, p.turnFontPx, center.x, center.y);
			}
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
	this.mItemCount = 0;
	this.mSyncRequested = false;
};
