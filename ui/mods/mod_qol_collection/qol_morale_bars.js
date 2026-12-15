"use strict";

// Renders curved health & armor bars on the back side of every visible character:
//   - Inner arc (closer to character): Health bar (full curve), with an active Nine Lives
//     icon at its base (until triggered) and temporary injury/bleeding icons stacked upward
//     on the inside between the health bar and the character.
//   - Outer arc (just outside the health bar on the same side): Head Armor on the top half,
//     a small gap in the middle, then Body Armor on the bottom half.
//   - Fixed-capacity layered tracking (default 120 per full bar): when remaining value exceeds
//     capacity, the track behind the active draining bar is filled with a deeper shade of the
//     same color ("peeling off a layer"), while the final <= capacity bar reveals the dark empty
//     track behind it. Every bar has crisp thin black borders and optional yellow DR glow.
//   - Zero-lag camera pan & zoom: each actor's overlay lives in a fixed 220x220 local space
//     and moves/scales purely via GPU translate3d() + scale() with cached viewport center,
//     doing ZERO DOM/SVG rebuilds and ZERO layout reflows on camera drag or zoom.
var QoL_MoraleBars = function( _onRequestSync )
{
	this.mContainer = null;
	this.mOnRequestSync = (typeof _onRequestSync === 'function') ? _onRequestSync : null;
	this.mItems = {};
	this.mItemCount = 0;
	this.mSyncRequested = false;
	this.mCachedCenterX = 0;
	this.mCachedCenterY = 0;
	this.mCam = {
		camX: 0,
		camY: 0,
		zoom: 1.0,
		level: 0,
		uiScale: 1.0,
		offsetY: 6.0,
		turnFontScale: 0.8
	};
	this.mResizeHandler = null;
};

QoL_MoraleBars.SVG_NS = 'http://www.w3.org/2000/svg';
QoL_MoraleBars.ARC_BOX_WORLD = 96.0;
QoL_MoraleBars.CANVAS_SIZE = 220;    // Generous 220x220 local canvas centered at (110,110) so wide offsets/armor/glow never clip
QoL_MoraleBars.CENTER = 110.0;
QoL_MoraleBars.TURN_GLYPH_H = 93.5;
QoL_MoraleBars.HALF_H = 35.0;
QoL_MoraleBars.STROKE_W = 4.8;
QoL_MoraleBars.ARMOR_SHIFT = 8.4;

QoL_MoraleBars.prototype.refreshCenter = function()
{
	var el = (this.mContainer !== null && this.mContainer.length > 0) ? this.mContainer[0] : null;
	var w = (el !== null && el.clientWidth > 0) ? el.clientWidth : 0;
	var h = (el !== null && el.clientHeight > 0) ? el.clientHeight : 0;
	if (!w || w <= 0)
		w = window.innerWidth || $(window).width() || 1280;
	if (!h || h <= 0)
		h = window.innerHeight || $(window).height() || 720;
	this.mCachedCenterX = w * 0.5;
	this.mCachedCenterY = h * 0.5;
};

QoL_MoraleBars.prototype.create = function( _parentDiv )
{
	var self = this;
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

	this.mResizeHandler = function()
	{
		self.refreshCenter();
		self.applyAllTransforms();
	};
	$(window).on('resize.qolmb', this.mResizeHandler);
};

QoL_MoraleBars.prototype.destroy = function()
{
	if (this.mResizeHandler !== null)
	{
		$(window).off('resize.qolmb', this.mResizeHandler);
		this.mResizeHandler = null;
	}
	this.clear();
	if (this.mContainer !== null)
	{
		this.mContainer.remove();
		this.mContainer = null;
	}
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

// Precomputes curve geometry in 220x220 local space (centered at 110,110) for a given side, horizontal offset, and curvature.
QoL_MoraleBars.prototype.buildCurveSpec = function( _isLeft, _offsetXWorld, _curvature )
{
	var offWorld = (_offsetXWorld !== undefined && _offsetXWorld !== null) ? _offsetXWorld : 50.0;
	var curv = (_curvature !== undefined && _curvature !== null) ? Math.max(0.0, _curvature) : 0.15;
	var halfH = QoL_MoraleBars.HALF_H;
	var center = QoL_MoraleBars.CENTER;
	var apexDist = (offWorld / QoL_MoraleBars.ARC_BOX_WORLD) * 100.0;
	var apexX = _isLeft ? (center - apexDist) : (center + apexDist);
	var bulge = curv * 12.0;

	if (bulge < 0.25)
	{
		return {
			isLeft: _isLeft,
			straight: true,
			apexX: apexX,
			halfH: halfH,
			cy: center
		};
	}

	var baseR = (halfH * halfH + bulge * bulge) / (2.0 * bulge);
	var halfAngle = Math.asin(Math.min(0.999, halfH / baseR));
	var cx = _isLeft ? (apexX + baseR) : (apexX - baseR);

	return {
		isLeft: _isLeft,
		straight: false,
		apexX: apexX,
		halfH: halfH,
		baseR: baseR,
		halfAngle: halfAngle,
		cx: cx,
		cy: center
	};
};

// Computes (x, y) in 220x220 local space along the curve at _radialShift (>0 outward away from
// character, <0 inward toward character) and _frac (0 = bottom tip, 0.5 = middle, 1 = top tip).
QoL_MoraleBars.prototype.curvePoint = function( _spec, _radialShift, _frac )
{
	if (_spec.straight)
	{
		var dir = _spec.isLeft ? -1.0 : 1.0;
		return {
			x: _spec.apexX + dir * _radialShift,
			y: _spec.cy + _spec.halfH - _frac * (_spec.halfH * 2.0)
		};
	}

	var r = Math.max(6.0, _spec.baseR + _radialShift);
	var half = _spec.halfAngle;
	var span = half * 2.0;
	var angle = _spec.isLeft ? ((Math.PI - half) + _frac * span) : (half - _frac * span);
	return {
		x: _spec.cx + r * Math.cos(angle),
		y: _spec.cy + r * Math.sin(angle)
	};
};

// Builds an SVG path string from _fracStart to _fracEnd (bottom-to-top) at _radialShift.
QoL_MoraleBars.prototype.curvePath = function( _spec, _radialShift, _fracStart, _fracEnd )
{
	var f0 = Math.max(0.0, Math.min(1.0, _fracStart));
	var f1 = Math.max(0.0, Math.min(1.0, _fracEnd));
	if (f1 - f0 < 0.005)
		f1 = Math.min(1.0, f0 + 0.005);

	var p0 = this.curvePoint(_spec, _radialShift, f0);
	var p1 = this.curvePoint(_spec, _radialShift, f1);

	if (_spec.straight)
	{
		return 'M ' + p0.x.toFixed(2) + ' ' + p0.y.toFixed(2)
			+ ' L ' + p1.x.toFixed(2) + ' ' + p1.y.toFixed(2);
	}

	var r = Math.max(6.0, _spec.baseR + _radialShift);
	var sweep = _spec.isLeft ? 1 : 0;
	return 'M ' + p0.x.toFixed(2) + ' ' + p0.y.toFixed(2)
		+ ' A ' + r.toFixed(2) + ' ' + r.toFixed(2) + ' 0 0 ' + sweep + ' '
		+ p1.x.toFixed(2) + ' ' + p1.y.toFixed(2);
};

// Splits a total value into (layers * capacity) + barVal, where barVal is in 1..capacity.
// layers === 0 means the unit is on its final bar; layers > 0 means extra full bar(s) sit underneath.
QoL_MoraleBars.prototype.splitCapacity = function( _value, _capacity )
{
	var cap = Math.max(10, _capacity || 120);
	var v = Math.max(0, Math.round(_value));
	if (v <= 0)
		return { layers: 0, barVal: 0, cap: cap };
	var layers = Math.floor((v - 1) / cap);
	var barVal = v - layers * cap;
	return { layers: layers, barVal: barVal, cap: cap };
};

QoL_MoraleBars.prototype.createEntry = function( _id )
{
	// Fixed 220x220 local coordinate space centered at (110,110); positioned & zoom-scaled via GPU transform.
	var canvasPx = QoL_MoraleBars.CANVAS_SIZE + 'px';
	var root = $('<div class="qol-mb-root no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: canvasPx,
		height: canvasPx,
		display: 'block',
		overflow: 'visible',
		'-webkit-transform-origin': '0 0',
		'transform-origin': '0 0',
		'pointer-events': 'none'
	});

	var turnNum = $('<div class="qol-mb-turn-order no-pointer-events"/>').css({
		left: QoL_MoraleBars.CENTER + 'px',
		bottom: (QoL_MoraleBars.CANVAS_SIZE - (QoL_MoraleBars.CENTER - QoL_MoraleBars.HALF_H) + 4) + 'px',
		'pointer-events': 'none'
	});

	var svgHost = $('<div class="qol-mb-svg-host no-pointer-events"/>').css({
		position: 'absolute',
		top: '0px',
		left: '0px',
		width: canvasPx,
		height: canvasPx,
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
	root.append(nineLivesWrap);
	root.append(sideCol);

	this.mContainer.append(root);

	var entry = {
		id: _id,
		root: root,
		rootEl: root[0],
		turnNum: turnNum,
		turnNumEl: turnNum[0],
		svgHost: svgHost,
		nineLivesWrap: nineLivesWrap,
		sideCol: sideCol,
		svgSig: '',
		nineLivesSig: '',
		sideSig: '',
		wx: 0,
		wy: 0,
		tileLevel: 0,
		facingRight: true,
		hp: 0,
		capacity: 120,
		offsetX: 50.0,
		curvature: 0.15,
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
		turnOrder: 0,
		opacity: 0.7,
		lastTransform: '',
		lastTurnFontPx: 0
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

// Appends one curved bar section (optional yellow DR glow, crisp thin black-bordered track or
// deeper-colored layered backing bar when value > capacity, colored active draining bar with thin
// black border, and damage preview arc) onto _svg.
QoL_MoraleBars.prototype.renderArcSection = function( _svg, _spec, _opts )
{
	var value = Math.max(0, Math.round(_opts.value));
	var hadBefore = (_opts.hadBefore === true);
	var rShift = _opts.radialShift;
	var fStart = _opts.fracStart;
	var fEnd = _opts.fracEnd;
	var fSpan = fEnd - fStart;
	var strokeW = QoL_MoraleBars.STROKE_W;

	if (value <= 0 && !hadBefore)
		return;

	var split = this.splitCapacity(value, _opts.capacity);
	var hasFill = (value > 0);
	var hasBackingLayer = (split.layers > 0);
	var fillFrac = hasFill ? Math.max(0.035, split.barVal / split.cap) : 0.0;
	var fillEnd = fStart + fSpan * fillFrac;

	var trackD = this.curvePath(_spec, rShift, fStart, fEnd);
	var activeD = hasFill ? this.curvePath(_spec, rShift, fStart, fillEnd) : null;

	// 1. Yellow glowing outline outside the black border when damage reduction is active.
	//    When a deeper backing layer is present, the full bar is filled so wrap the whole track.
	if (_opts.hasDR && hasFill)
	{
		var glowD = hasBackingLayer ? trackD : activeD;
		_svg.appendChild(this.makeSvgEl('path', {
			d: glowD,
			fill: 'none',
			stroke: '#ffcc22',
			'stroke-opacity': '0.32',
			'stroke-width': (strokeW + 10.2).toFixed(2),
			'stroke-linecap': 'round'
		}));
		_svg.appendChild(this.makeSvgEl('path', {
			d: glowD,
			fill: 'none',
			stroke: '#ffe04a',
			'stroke-opacity': '0.66',
			'stroke-width': (strokeW + 6.4).toFixed(2),
			'stroke-linecap': 'round'
		}));
		_svg.appendChild(this.makeSvgEl('path', {
			d: glowD,
			fill: 'none',
			stroke: '#fff380',
			'stroke-opacity': '0.95',
			'stroke-width': (strokeW + 3.8).toFixed(2),
			'stroke-linecap': 'round'
		}));
	}

	// 2. Full 120-unit track with crisp thin black border.
	//    If value > capacity (hasBackingLayer), fill the track with a deeper shade of the bar
	//    color so it visually reads as another full bar sitting behind the draining top bar.
	//    On the final <= capacity bar, show the dark empty track behind the bar.
	_svg.appendChild(this.makeSvgEl('path', {
		d: trackD,
		fill: 'none',
		stroke: '#000000',
		'stroke-opacity': hasBackingLayer ? '0.94' : '0.88',
		'stroke-width': (strokeW + 2.2).toFixed(2),
		'stroke-linecap': 'round'
	}));
	_svg.appendChild(this.makeSvgEl('path', {
		d: trackD,
		fill: 'none',
		stroke: hasBackingLayer ? _opts.backingColor : 'rgba(18, 14, 12, 0.48)',
		'stroke-width': strokeW.toFixed(2),
		'stroke-linecap': 'round'
	}));

	if (!hasFill)
		return;

	// 3. Active draining curved bar with thin black border (sharper seam over the backing layer)
	_svg.appendChild(this.makeSvgEl('path', {
		d: activeD,
		fill: 'none',
		stroke: '#000000',
		'stroke-opacity': '0.95',
		'stroke-width': (strokeW + 2.0).toFixed(2),
		'stroke-linecap': 'round'
	}));
	_svg.appendChild(this.makeSvgEl('path', {
		d: activeD,
		fill: 'none',
		stroke: hasBackingLayer ? _opts.topFillColor : _opts.fillColor,
		'stroke-width': strokeW.toFixed(2),
		'stroke-linecap': 'round'
	}));

	// 4. Damage preview along the active bar (and spillover into the backing layer if it breaks through)
	var hasDmg = (_opts.isLethal === true || _opts.dmgAbs > 0.05);
	if (hasDmg)
	{
		var afterVal = (_opts.isLethal === true) ? 0 : Math.max(0, value - _opts.dmgAbs);
		var afterSplit = this.splitCapacity(afterVal, split.cap);
		var previewStart;
		var breaksLayer = (afterVal <= 0 || afterSplit.layers < split.layers);

		if (breaksLayer)
			previewStart = fStart;
		else
			previewStart = fStart + fSpan * (afterSplit.barVal / split.cap);

		if (afterVal <= 0 && hasBackingLayer)
		{
			// Lethal / total strip across multiple layers: highlight entire full bar
			var fullDmgPath = this.makeSvgEl('path', {
				d: trackD,
				fill: 'none',
				stroke: _opts.dmgColor,
				'stroke-width': (strokeW + 0.2).toFixed(2),
				'stroke-linecap': 'round'
			});
			if (_opts.blinkDmg)
				fullDmgPath.setAttribute('class', 'qol-mb-dmg-blinking');
			_svg.appendChild(fullDmgPath);
		}
		else
		{
			if (fillEnd > previewStart + 0.002)
			{
				var dmgD = this.curvePath(_spec, rShift, previewStart, fillEnd);
				var dmgPath = this.makeSvgEl('path', {
					d: dmgD,
					fill: 'none',
					stroke: _opts.dmgColor,
					'stroke-width': (strokeW + 0.2).toFixed(2),
					'stroke-linecap': 'round'
				});
				if (_opts.blinkDmg)
					dmgPath.setAttribute('class', 'qol-mb-dmg-blinking');
				_svg.appendChild(dmgPath);
			}

			// If damage peels off the entire top bar and bites into the backing layer underneath,
			// also show the spilled portion along the exposed backing track.
			if (breaksLayer && hasBackingLayer && fillEnd < fEnd - 0.005)
			{
				var spillStart = (split.layers - afterSplit.layers >= 2)
					? fillEnd
					: Math.max(fillEnd, fStart + fSpan * (afterSplit.barVal / split.cap));
				if (fEnd > spillStart + 0.002)
				{
					var spillD = this.curvePath(_spec, rShift, spillStart, fEnd);
					var spillPath = this.makeSvgEl('path', {
						d: spillD,
						fill: 'none',
						stroke: _opts.dmgColor,
						'stroke-opacity': '0.72',
						'stroke-width': (strokeW + 0.1).toFixed(2),
						'stroke-linecap': 'round'
					});
					if (_opts.blinkDmg)
						spillPath.setAttribute('class', 'qol-mb-dmg-blinking');
					_svg.appendChild(spillPath);
				}
			}
		}
	}
};

QoL_MoraleBars.prototype.renderNineLives = function( _entry, _spec )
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

	var iconSz = 18;
	var basePt = this.curvePoint(_spec, 0.0, 0.0);
	var sig = icon + '|' + basePt.x.toFixed(1) + '|' + basePt.y.toFixed(1) + '|' + Math.round(_entry.opacity * 100);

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
		_entry.nineLivesWrap.css({
			display: 'block',
			left: Math.round(basePt.x - iconSz * 0.5) + 'px',
			top: Math.round(basePt.y - iconSz * 0.32) + 'px',
			width: iconSz + 'px',
			height: iconSz + 'px',
			opacity: _entry.opacity
		});
	}
	return true;
};

// Stacks temporary injury & bleeding icons upward along the inside of the health bar
// in fixed 220x220 local space (zoom-scaled automatically by entry.root).
QoL_MoraleBars.prototype.renderInsideInjuries = function( _entry, _spec, _hasNineLives )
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

	var sz = 18;
	var gap = 1;
	var colH = icons.length * sz + (icons.length - 1) * gap;
	var innerAnchor = this.curvePoint(_spec, -8.5, 0.5);
	var colLeft = _spec.isLeft ? Math.round(innerAnchor.x) : Math.round(innerAnchor.x - sz);
	var basePt = this.curvePoint(_spec, 0.0, 0.0);
	var bottomY = Math.round(basePt.y - (_hasNineLives ? 12.0 : 3.0));
	var sig = icons.join(',') + '|' + colLeft + '|' + bottomY + '|' + Math.round(_entry.opacity * 100);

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

		_entry.sideCol.css({
			display: 'block',
			left: colLeft + 'px',
			top: (bottomY - colH) + 'px',
			width: sz + 'px',
			height: colH + 'px'
		});
	}
};

// Rebuilds SVG/icons in 100x100 local space ONLY when actor stats/facing/curve settings change.
// NEVER called on camera drag or zoom!
QoL_MoraleBars.prototype.renderEntryContent = function( _entry )
{
	var isLeft = _entry.facingRight;
	var spec = this.buildCurveSpec(isLeft, _entry.offsetX, _entry.curvature);

	var svgSig = [
		isLeft ? 'L' : 'R',
		_entry.capacity,
		Math.round(_entry.offsetX * 10),
		Math.round(_entry.curvature * 100),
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

	if (_entry.svgSig !== svgSig)
	{
		_entry.svgSig = svgSig;
		_entry.svgHost.empty();

		var cs = QoL_MoraleBars.CANVAS_SIZE;
		var svg = this.makeSvgEl('svg', {
			viewBox: '0 0 ' + cs + ' ' + cs,
			width: cs,
			height: cs
		});
		svg.style.display = 'block';
		svg.style.overflow = 'visible';
		svg.style.pointerEvents = 'none';
		svg.style.opacity = '' + _entry.opacity;

		// Outer arc (same side, outside Health): Head Armor top half + gap + Body Armor bottom half
		this.renderArcSection(svg, spec, {
			value: _entry.headArmor,
			hadBefore: _entry.hadHeadArmor,
			capacity: _entry.capacity,
			radialShift: QoL_MoraleBars.ARMOR_SHIFT,
			fracStart: 0.56,
			fracEnd: 1.0,
			fillColor: '#dce3ec',
			topFillColor: '#f2f6fc',
			backingColor: '#6c7684',
			dmgColor: '#ffffff',
			blinkDmg: true,
			dmgAbs: _entry.headDmgAbs,
			isLethal: false,
			hasDR: _entry.drHead
		});

		this.renderArcSection(svg, spec, {
			value: _entry.bodyArmor,
			hadBefore: _entry.hadBodyArmor,
			capacity: _entry.capacity,
			radialShift: QoL_MoraleBars.ARMOR_SHIFT,
			fracStart: 0.0,
			fracEnd: 0.44,
			fillColor: '#9aa5b3',
			topFillColor: '#bcc7d6',
			backingColor: '#48515d',
			dmgColor: '#ffffff',
			blinkDmg: true,
			dmgAbs: _entry.bodyDmgAbs,
			isLethal: false,
			hasDR: _entry.drBody
		});

		// Inner arc: Health (full curve; deeper crimson backing when > capacity)
		this.renderArcSection(svg, spec, {
			value: _entry.hp,
			hadBefore: true,
			capacity: _entry.capacity,
			radialShift: 0.0,
			fracStart: 0.0,
			fracEnd: 1.0,
			fillColor: '#e62d26',
			topFillColor: '#ff5238',
			backingColor: '#7f1411',
			dmgColor: '#ffd82b',
			blinkDmg: false,
			dmgAbs: _entry.hpDmgAbs,
			isLethal: _entry.hpLethal,
			hasDR: _entry.drHp
		});

		_entry.svgHost[0].appendChild(svg);
	}

	var hasNineLives = this.renderNineLives(_entry, spec);
	this.renderInsideInjuries(_entry, spec, hasNineLives);
};

// Pure GPU transform update: zero DOM rebuilds, zero layout reflows, sub-pixel accurate.
QoL_MoraleBars.prototype.applyTransform = function( _entry )
{
	var cam = this.mCam;
	var f = 1.0 / (cam.zoom * cam.uiScale);
	var sx, sy, boxSize, turnFontPx;

	if (_entry.tileLevel > cam.level)
	{
		var levelDrop = (_entry.tileLevel - cam.level) * 40.0;
		sx = this.mCachedCenterX + (_entry.wx - cam.camX) * f;
		sy = this.mCachedCenterY + (cam.camY - _entry.wy + levelDrop) * f;
		boxSize = Math.max(44.0, Math.min(120.0, 56.0 / cam.uiScale));
		turnFontPx = Math.max(9.0, Math.min(48.0, 22.0 * cam.turnFontScale / cam.uiScale));
	}
	else
	{
		sx = this.mCachedCenterX + (_entry.wx - cam.camX) * f;
		sy = this.mCachedCenterY + (cam.camY - (_entry.wy + cam.offsetY)) * f;
		boxSize = Math.max(44.0, Math.min(220.0, QoL_MoraleBars.ARC_BOX_WORLD * f));
		var turnScale = _entry.turnOrder > 0 ? Math.max(0.25, 0.40 - 0.01 * _entry.turnOrder) : 0.30;
		turnFontPx = Math.max(9.0, Math.min(72.0, QoL_MoraleBars.TURN_GLYPH_H * turnScale * cam.turnFontScale * f));
	}

	var scale = boxSize * 0.01;
	var tx = sx - QoL_MoraleBars.CENTER * scale;
	var ty = sy - QoL_MoraleBars.CENTER * scale;
	var tf = 'translate3d(' + tx.toFixed(1) + 'px,' + ty.toFixed(1) + 'px,0) scale(' + scale.toFixed(4) + ')';

	if (_entry.lastTransform !== tf)
	{
		_entry.lastTransform = tf;
		_entry.rootEl.style.webkitTransform = tf;
		_entry.rootEl.style.transform = tf;
	}

	if (_entry.turnOrder > 0)
	{
		var localFont = Math.max(8, Math.round(turnFontPx / scale));
		if (_entry.lastTurnFontPx !== localFont)
		{
			_entry.lastTurnFontPx = localFont;
			_entry.turnNumEl.style.fontSize = localFont + 'px';
		}
	}
};

QoL_MoraleBars.prototype.applyAllTransforms = function()
{
	var keys = Object.keys(this.mItems);
	for (var i = 0; i < keys.length; ++i)
	{
		this.applyTransform(this.mItems[keys[i]]);
	}
};

QoL_MoraleBars.prototype.setEntries = function( _entries )
{
	if (this.mContainer === null || !jQuery.isArray(_entries))
		return;

	this.mSyncRequested = false;
	this.refreshCenter();

	var keep = {};

	for (var i = 0; i < _entries.length; ++i)
	{
		var data = _entries[i];
		keep[data.id] = true;

		if (i === 0 && data.zoom !== undefined && data.zoom !== null && data.zoom > 0)
		{
			this.mCam.camX = data.camX;
			this.mCam.camY = data.camY;
			this.mCam.zoom = data.zoom;
			this.mCam.level = data.camLevel;
			this.mCam.uiScale = (data.uiScale > 0) ? data.uiScale : 1.0;
			this.mCam.offsetY = (data.offsetY !== undefined && data.offsetY !== null) ? data.offsetY : 6.0;
			this.mCam.turnFontScale = (data.turnFontScale > 0) ? data.turnFontScale : 0.8;
		}

		var entry = this.mItems[data.id];
		if (entry === undefined)
			entry = this.createEntry(data.id);

		var opacity = (data.opacity !== undefined && data.opacity !== null) ? data.opacity : 0.7;
		entry.opacity = opacity;
		entry.wx = (data.wx !== undefined && data.wx !== null) ? data.wx : 0;
		entry.wy = (data.wy !== undefined && data.wy !== null) ? data.wy : 0;
		entry.tileLevel = (data.tileLevel !== undefined && data.tileLevel !== null) ? data.tileLevel : 0;
		entry.facingRight = (data.facingRight === true);
		entry.hp = (data.hp !== undefined && data.hp !== null && data.hp > 0) ? data.hp : 0;
		entry.capacity = (data.capacity !== undefined && data.capacity !== null && data.capacity >= 10) ? data.capacity : 120;
		entry.offsetX = (data.offsetX !== undefined && data.offsetX !== null) ? data.offsetX : 50.0;
		entry.curvature = (data.curvature !== undefined && data.curvature !== null) ? data.curvature : 0.15;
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

		var turnOrder = (data.turnOrder !== undefined && data.turnOrder !== null) ? data.turnOrder : 0;
		entry.turnOrder = turnOrder;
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

		this.renderEntryContent(entry);
		this.applyTransform(entry);
	}

	var self = this;
	Object.keys(this.mItems).forEach(function( _id )
	{
		if (!(_id in keep))
			self.removeEntry(_id);
	});
};

// Ultra-fast camera drag/zoom/movement update: applies GPU transforms across all entries
// with zero SVG rebuilds and zero layout reflows.
QoL_MoraleBars.prototype.updateCamera = function( _cam )
{
	if (this.mContainer === null || _cam === null || _cam === undefined)
		return;

	if (this.mItemCount === 0)
	{
		if (!this.mSyncRequested && this.mOnRequestSync !== null)
		{
			this.mSyncRequested = true;
			this.mOnRequestSync();
		}
		return;
	}

	if (this.mCachedCenterX <= 0 || this.mCachedCenterY <= 0)
		this.refreshCenter();

	this.mCam.camX = _cam.camX;
	this.mCam.camY = _cam.camY;
	this.mCam.zoom = (_cam.zoom > 0) ? _cam.zoom : 1.0;
	this.mCam.level = _cam.level;
	this.mCam.uiScale = (_cam.uiScale > 0) ? _cam.uiScale : 1.0;
	this.mCam.offsetY = (_cam.offsetY !== undefined && _cam.offsetY !== null) ? _cam.offsetY : 6.0;
	this.mCam.turnFontScale = (_cam.turnFontScale > 0) ? _cam.turnFontScale : 0.8;

	if (jQuery.isArray(_cam.moved))
	{
		for (var i = 0; i < _cam.moved.length; ++i)
		{
			var m = _cam.moved[i];
			var entry = this.mItems[m.id];
			if (entry !== undefined)
			{
				entry.wx = m.wx;
				entry.wy = m.wy;
				entry.tileLevel = m.tileLevel;
				var nextFacing = (m.facingRight === true);
				if (entry.facingRight !== nextFacing)
				{
					entry.facingRight = nextFacing;
					this.renderEntryContent(entry);
				}
			}
		}
	}

	this.applyAllTransforms();
};

// Legacy position endpoint kept for safety
QoL_MoraleBars.prototype.updatePositions = function( _positions )
{
	if (this.mContainer === null || !jQuery.isArray(_positions))
		return;
	if (_positions.length > 0 && this.mItemCount === 0 && !this.mSyncRequested && this.mOnRequestSync !== null)
	{
		this.mSyncRequested = true;
		this.mOnRequestSync();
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
	this.mCachedCenterX = 0;
	this.mCachedCenterY = 0;
};
