shader_type canvas_item;

uniform float bank_angle = 0.0;
uniform float perspective_strength = 0.08;
uniform float sprite_width = 80.0;

void vertex() {
	float c = cos(bank_angle);
	float s = sin(bank_angle);
	float half_w = sprite_width * 0.5;
	float px = VERTEX.x - half_w;
	VERTEX.x = half_w + px * c;
	VERTEX.y += px * s * perspective_strength;
}
